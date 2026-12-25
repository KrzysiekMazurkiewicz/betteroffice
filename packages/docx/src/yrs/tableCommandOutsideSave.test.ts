import { afterEach, describe, expect, test } from 'bun:test';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { unzipContainer } from '../wasm/opc';
import {
  closeCommandEngines, command, execute, openCommandEngine, selection, TIMEOUT, type OpenedCommandArm,
} from './residentCommandTestSupport';

const paragraph = (content: string, attributes = '') => `<w:p${attributes}>${content}</w:p>`;
const run = (text: string) => `<w:r w:rsidRPr="00BB0002"><w:t>${text}</w:t></w:r>`;
const cell = (content: string, properties = '<w:tcW w:w="2000" w:type="dxa"/>') =>
  `<w:tc><w:tcPr>${properties}</w:tcPr>${content}</w:tc>`;
const row = (cells: string, extra = '') => `<w:tr w:rsidR="00CC0003">${extra}${cells}</w:tr>`;
const table = (rows: string, columns = 2) =>
  `<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr><w:tblGrid>${
    '<w:gridCol w:w="2000"/>'.repeat(columns)
  }</w:tblGrid>${rows}</w:tbl>`;
const text = (value: string) => paragraph(run(value), ' w:rsidR="00AA0001"');

const EXCEPTION = '<w:tblPrEx><w:tblW w:w="1" w:type="dxa"/></w:tblPrEx>';
const EDITABLE =
  `<w:p w:rsidR="00AA0001"><w:permStart w:id="9" w:edGrp="everyone"/>${run('editable')}<w:permEnd w:id="9"/></w:p>`;
const TAGGED = `<w:p><w:customXml w:uri="urn:x" w:element="e">${run('tagged')}</w:customXml></w:p>`;
const OTHER = table(row(cell(text('x1'), '<w:hideMark/><w:tcFitText/>') + cell(text('x2')), EXCEPTION));
const BEFORE = text('Before') + EDITABLE.replaceAll('"9"', '"8"') + TAGGED;
const AFTER = EDITABLE + TAGGED + OTHER + text('After');
const CELL_EDITABLE =
  `<w:p w:rsidR="00AA0004"><w:permStart w:id="7" w:edGrp="everyone"/>${run('b1')}<w:permEnd w:id="7"/></w:p>`;
const ROWS = [
  row(cell(text('a0')) + cell(text('a1'))),
  row(cell(text('b0')) + cell(CELL_EDITABLE)),
  row(cell(text('c0')) + cell(text('c1')), EXCEPTION),
];
const TARGET = table(ROWS.join(''));

type Arm = OpenedCommandArm;
type Edit = (arm: Arm, text: string) => void;

const documentXml = (bytes: Uint8Array, part = 'word/document.xml') =>
  new TextDecoder().decode(unzipContainer(bytes)[part]);

async function save(arm: Arm): Promise<Uint8Array> {
  return new Uint8Array(await arm.engine.save(arm.bytes.slice(), arm.hostJson ?? '', undefined, [], { full: false }));
}

function storyOf(arm: Arm, value: string): string {
  const found = arm.engine.geometryReader.storyIds()
    .find((story) => arm.engine.paragraphs(story).some((entry) => entry.text === value));
  if (!found) throw new Error(`No story holds ${value}`);
  return found;
}

function place(arm: Arm, value: string): void {
  const story = storyOf(arm, value);
  const at = arm.engine.paragraphs(story).find((entry) => entry.text === value)!;
  execute(arm, command(arm, 'select', { selection: selection(at.paraId, 0, 0, story) }));
}

const applied = (result: { status: string }) => expect(result.status).toBe('applied');

function merge(row: number, column: number): Edit {
  return (arm, value) => {
    const [, story, index] = /^(.*):t(\d+):r\d+c\d+$/.exec(storyOf(arm, value))!;
    const at = (row: number, column: number) => ({ story: story!, tableIndex: Number(index), row, column });
    arm.engine.setCellSelection({ anchor: at(0, 0), head: at(row, column) });
    applied(execute(arm, command(arm, 'mergeTableCells', {})));
  };
}

const at = (edit: (arm: Arm) => { status: string }): Edit => (arm, value) => {
  place(arm, value);
  applied(edit(arm));
};
const EDITS: Record<string, Edit> = {
  'inserting a row': at((arm) => execute(arm, command(arm, 'insertTableRow', { side: 'below' }))),
  'deleting a row': at((arm) => execute(arm, command(arm, 'deleteTableRow', {}))),
  'inserting a column': at((arm) => execute(arm, command(arm, 'insertTableColumn', { side: 'right' }))),
  'inserting the first column': at((arm) => execute(arm, command(arm, 'insertTableColumn', { side: 'left' }))),
  'deleting a column': at((arm) => execute(arm, command(arm, 'deleteTableColumn', {}))),
  'merging cells of a row': merge(0, 1),
  'merging cells of a column': merge(1, 0),
  'merging a block of cells': merge(1, 1),
  'splitting a cell into rows': at((arm) => execute(arm, command(arm, 'splitTableCell', { rows: 2, columns: 1 }))),
  'splitting a cell into columns': at((arm) => execute(arm, command(arm, 'splitTableCell', { rows: 1, columns: 2 }))),
  'deleting the table': at((arm) => execute(arm, command(arm, 'deleteTable', {}))),
};

const ROOT = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"';

/** Opens a document whose header or footnotes part is `xml`. */
async function openWithPart(part: 'header' | 'footnotes', xml: string): Promise<Arm> {
  const plain = await openCommandEngine([], { bodyXml: BEFORE });
  const parts = new Map(Object.entries(unzipContainer(plain.bytes)));
  const patch = (path: string, from: string, to: string) =>
    parts.set(path, toBytes(new TextDecoder().decode(parts.get(path)).replace(from, to)));
  patch('[Content_Types].xml', '</Types>', `<Override PartName="/word/${part}.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.${part}+xml"/></Types>`);
  patch('word/_rels/document.xml.rels', '</Relationships>', `<Relationship Id="rIdPart" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/${part}" Target="${part}.xml"/></Relationships>`);
  patch('word/document.xml', '<w:sectPr/>', part === 'header'
    ? '<w:sectPr><w:headerReference w:type="default" r:id="rIdPart"/></w:sectPr>'
    : `${paragraph('<w:r><w:footnoteReference w:id="1"/></w:r><w:r><w:footnoteReference w:id="2"/></w:r>')}<w:sectPr/>`);
  parts.set(`word/${part}.xml`, toBytes(xml));
  return openCommandEngine([], { bytes: new Uint8Array(rezipPartsToArrayBuffer(parts)) });
}

/** The table `xml` holds between `before` and `after`, which it must hold unchanged. */
function between(xml: string, before: string, after: string): string {
  const start = xml.indexOf('<w:body>') + '<w:body>'.length;
  const end = xml.lastIndexOf('<w:sectPr/>');
  const body = xml.slice(start, end);
  expect(body.slice(0, before.length)).toBe(before);
  expect(body.slice(-after.length)).toBe(after);
  return body.slice(before.length, body.length - after.length);
}

afterEach(closeCommandEngines);

describe('a table command leaves the rest of the part as it was', () => {
  for (const [name, edit] of Object.entries(EDITS)) {
    test(name, async () => {
      const arm = await openCommandEngine([], { bodyXml: BEFORE + TARGET + AFTER });
      const original = documentXml(arm.bytes);
      edit(arm, 'a0');
      const saved = await save(arm);
      const written = between(documentXml(saved), BEFORE, AFTER);
      expect(written).not.toBe(TARGET);
      if (name === 'deleting the table') expect(written).toBe('');

      const reopened = await openCommandEngine([], { bytes: saved });
      expect(reopened.engine.tablePayload('body', 0)?.grid).toEqual(arm.engine.tablePayload('body', 0)?.grid);
      expect(documentXml(await save(reopened))).toBe(documentXml(saved));

      applied(execute(arm, command(arm, 'undo', {})));
      expect(documentXml(await save(arm))).toBe(original);
      applied(execute(arm, command(arm, 'redo', {})));
      expect(between(documentXml(await save(arm)), BEFORE, AFTER)).toHaveLength(written.length);
    }, TIMEOUT);

    test(`${name} beside another table and inside a content control`, async () => {
      const open = '<w:sdt><w:sdtPr><w:alias w:val="Block"/><w:id w:val="77"/></w:sdtPr><w:sdtContent>';
      const close = `${text('inside')}</w:sdtContent></w:sdt>`;
      const before = BEFORE + open + OTHER;
      const arm = await openCommandEngine([], { bodyXml: before + TARGET + close + AFTER });
      edit(arm, 'a0');
      between(documentXml(await save(arm)), before, close + AFTER);
    }, TIMEOUT);

    test(`${name} nested in a cell`, async () => {
      const [before, after] = table(row(cell(text('o0') + 'TARGET' + EDITABLE) + cell(TAGGED), EXCEPTION)).split('TARGET');
      const arm = await openCommandEngine([], { bodyXml: BEFORE + before! + TARGET + after! + text('After') });
      edit(arm, 'a0');
      between(documentXml(await save(arm)), BEFORE + before!, after! + text('After'));
    }, TIMEOUT);

    test(`${name} around a nested table`, async () => {
      const nested = table(row(cell(EDITABLE.replaceAll('"9"', '"6"')) + cell(text('n1')), EXCEPTION));
      const target = table(ROWS[0]! + ROWS[1]! + row(cell(text('c0')) + cell(nested + text('c1'))));
      const arm = await openCommandEngine([], { bodyXml: BEFORE + target + AFTER });
      edit(arm, 'a0');
      const written = between(documentXml(await save(arm)), BEFORE, AFTER);
      if (name !== 'deleting the table') expect(written).toContain(EDITABLE.replaceAll('"9"', '"6"'));
    }, TIMEOUT);

    for (const part of ['header', 'footnotes'] as const) {
      test(`${name} in ${part === 'header' ? 'a header' : 'a footnote'}`, async () => {
        const [open, close] = part === 'header'
          ? [`<w:hdr ${ROOT}>`, '</w:hdr>']
          : [`<w:footnotes ${ROOT}><w:footnote w:id="1">${text('first note')}</w:footnote><w:footnote w:id="2">`, '</w:footnote></w:footnotes>'];
        const arm = await openWithPart(part, open + BEFORE + TARGET + AFTER + close);
        const document = documentXml(arm.bytes);
        edit(arm, 'a0');
        const saved = await save(arm);
        expect(documentXml(saved)).toBe(document);
        const written = documentXml(saved, `word/${part}.xml`);
        expect(written.slice(0, (open + BEFORE).length)).toBe(open + BEFORE);
        expect(written.slice(-(AFTER + close).length)).toBe(AFTER + close);
        expect(written).not.toContain(TARGET);
      }, TIMEOUT);
    }
  }
});

describe('a table command keeps what it does not change inside the table', () => {
  const kept = [ROWS[1]!, ROWS[2]!];
  const cells = [cell(text('a1')), cell(text('b0')), cell(CELL_EDITABLE), cell(text('c0')), cell(text('c1')), EXCEPTION];
  const expected: Record<string, string[]> = {
    'inserting a column': cells,
    'inserting the first column': cells,
    'deleting a column': [cell(text('a1')), cell(CELL_EDITABLE), cell(text('c1')), EXCEPTION],
    'merging cells of a row': kept,
    'merging cells of a column': [cell(text('a1')), cell(CELL_EDITABLE), ROWS[2]!, text('b0')],
    'merging a block of cells': [CELL_EDITABLE, ROWS[2]!, text('b0')],
    'splitting a cell into rows': kept,
    'splitting a cell into columns': [cell(text('a1')), cell(CELL_EDITABLE), cell(text('c1')), EXCEPTION],
  };
  for (const [name, parts] of Object.entries(expected)) {
    test(name, async () => {
      const arm = await openCommandEngine([], { bodyXml: BEFORE + TARGET + AFTER });
      EDITS[name]!(arm, 'a0');
      const written = between(documentXml(await save(arm)), BEFORE, AFTER);
      for (const part of parts) expect(written).toContain(part);
    }, TIMEOUT);
  }
});

test('a range that starts in the table and ends behind it keeps both ends', async () => {
  const crossing = (first: string, last: string) => [
    table(row(cell(paragraph(first + run('a0'))) + cell(text('a1'))) + ROWS[1]!),
    paragraph(run('end') + last) + AFTER,
  ] as const;
  const [target, after] = crossing('<w:permStart w:id="5" w:edGrp="everyone"/>', '<w:permEnd w:id="5"/>');
  for (const name of ['inserting a column', 'deleting the table']) {
    const arm = await openCommandEngine([], { bodyXml: BEFORE + target + after });
    EDITS[name]!(arm, 'a0');
    const written = documentXml(await save(arm));
    expect(written.split('<w:permStart w:id="5"')).toHaveLength(2);
    expect(written.split('<w:permEnd w:id="5"/>')).toHaveLength(2);
    if (name === 'inserting a column') between(written, BEFORE, after);
  }
}, TIMEOUT);
