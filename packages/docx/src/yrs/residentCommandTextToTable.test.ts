import { afterEach, expect, test } from 'bun:test';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { unzipContainer } from '../wasm/opc';
import {
  TIMEOUT, closeCommandEngines, command, execute, openCommandEngine, type OpenedCommandArm,
} from './residentCommandTestSupport';
import type { DocxCommandPayloads } from './residentCommandProtocol';
import { decodeDocxHostJson } from './yrsSessionFacade';

const run = (text: string, properties = '') => `<w:r>${properties && `<w:rPr>${properties}</w:rPr>`}<w:t xml:space="preserve">${text}</w:t></w:r>`;
const paragraph = (content: string, properties = '') => `<w:p>${properties && `<w:pPr>${properties}</w:pPr>`}${content}</w:p>`;
const tab = '<w:r><w:tab/></w:r>';
const rich = [
  paragraph(`<w:hyperlink r:id="rLink">${run('Link')}</w:hyperlink>${tab}<w:fldSimple w:instr=" DATE ">${run('today')}</w:fldSimple>`),
  '<w:bookmarkStart w:id="7" w:name="between"/><w:bookmarkEnd w:id="7"/>',
  paragraph(`<w:commentRangeStart w:id="0"/>${run('Noted')}${tab}${run('twice', '<w:b/>')}<w:commentRangeEnd w:id="0"/><w:r><w:commentReference w:id="0"/></w:r>`),
  paragraph(`${run('Foot')}<w:r><w:footnoteReference w:id="1"/></w:r>`, '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr>'),
].join('');

function source(body: string): Uint8Array {
  const ns = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"';
  const office = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const kinds = { document: 'document.main', numbering: 'numbering', comments: 'comments', footnotes: 'footnotes' };
  const parts = {
    '[Content_Types].xml': '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>' +
      Object.entries(kinds).map(([name, type]) => `<Override PartName="/word/${name}.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.${type}+xml"/>`).join('') + '</Types>',
    '_rels/.rels': `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rDoc" Type="${office}/officeDocument" Target="word/document.xml"/></Relationships>`,
    'word/_rels/document.xml.rels': '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
      ['numbering', 'comments', 'footnotes'].map((name) => `<Relationship Id="r-${name}" Type="${office}/${name}" Target="${name}.xml"/>`).join('') +
      `<Relationship Id="rLink" Type="${office}/hyperlink" Target="https://example.com/link" TargetMode="External"/></Relationships>`,
    'word/numbering.xml': `<w:numbering ${ns}><w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/></w:lvl></w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num></w:numbering>`,
    'word/comments.xml': `<w:comments ${ns}><w:comment w:id="0" w:author="Ada" w:date="2026-01-01T00:00:00Z">${paragraph(run('A comment'))}</w:comment></w:comments>`,
    'word/footnotes.xml': `<w:footnotes ${ns}><w:footnote w:id="1">${paragraph(run('A footnote'))}</w:footnote></w:footnotes>`,
    'word/document.xml': `<w:document ${ns}><w:body>${paragraph(run('Before'))}${body}${paragraph(run('After'))}<w:sectPr/></w:body></w:document>`,
  };
  return new Uint8Array(rezipPartsToArrayBuffer(new Map(Object.entries(parts).map(([name, xml]) => [name, toBytes(xml)]))));
}

const open = (bytes: Uint8Array): Promise<OpenedCommandArm> => openCommandEngine([], { bytes });

/** Selects from the start of body paragraph `first` to `offset` in paragraph `last`. */
function select(arm: OpenedCommandArm, first: number, last: number, offset: number): void {
  const at = (index: number, offset: number) => ({ story: 'body', paraId: arm.engine.paragraphs('body')[index]!.paraId, offset });
  execute(arm, command(arm, 'select', { selection: { anchor: at(first, 0), focus: at(last, offset) } }));
}

const convert = (arm: OpenedCommandArm, payload: Partial<DocxCommandPayloads['convertTextToTable']> = {}) =>
  execute(arm, command(arm, 'convertTextToTable', { separator: 'tab', ...payload }));

type Row = { cells: { story: string }[] };
const tableRows = (arm: OpenedCommandArm, index: number) => arm.engine.tablePayload('body', index)!.rows as Row[];
/** The text of the body's paragraphs, then the cells of its tables. */
function outline(arm: OpenedCommandArm): (string | string[][])[] {
  const text = (story: string) => arm.engine.paragraphs(story).map((entry) => entry.text).join('/');
  const tables = arm.engine.storySegments('body').filter((segment) => segment.kind === 'embed' && segment.embedKind === 'table');
  return [...arm.engine.paragraphs('body').map((entry) => entry.text), ...tables.map((_, index) =>
    tableRows(arm, index).map((row) => row.cells.map((cell) => text(cell.story))))];
}
const save = async (arm: OpenedCommandArm, bytes: Uint8Array) => {
  const { comments = [] } = decodeDocxHostJson(arm.hostJson!, bytes.slice()).document.package.document;
  return new Uint8Array(await arm.resident.save(bytes.slice(), arm.hostJson!, undefined, comments, { full: false }));
};
const documentXml = (bytes: Uint8Array) => new TextDecoder().decode(unzipContainer(bytes)['word/document.xml']);

afterEach(closeCommandEngines);

test('selected paragraphs become a table with the caret in its first cell and one undo brings them back', async () => {
  const arm = await open(source(paragraph(`${run('a')}${tab}${run('b')}`) + paragraph(run('c'))));
  const text = ['Before', 'a\tb', 'c', 'After'];
  // The selection reaches the start of the next paragraph, as after a triple click.
  select(arm, 1, 3, 0);
  expect(convert(arm).status).toBe('applied');
  const table = ['Before', 'After', [['a', 'b'], ['c', '']]];
  expect(outline(arm)).toEqual(table);
  expect(arm.state.selection!.focus).toMatchObject({ story: tableRows(arm, 0)[0]!.cells[0]!.story, offset: 0 });
  expect(execute(arm, command(arm, 'undo', {})).status).toBe('applied');
  expect(outline(arm)).toEqual(text);
  expect(execute(arm, command(arm, 'redo', {})).status).toBe('applied');
  expect(outline(arm)).toEqual(table);
}, TIMEOUT);

test('links, fields, comments, footnotes, lists and bookmarks survive saving, reopening and saving again', async () => {
  const bytes = source(rich);
  for (const [payload, columns] of [[{ separator: 'tab' }, 2], [{ separator: 'paragraph', columns: 2 }, 2], [{ separator: ';' }, 1]] as const) {
    const arm = await open(bytes);
    select(arm, 1, 3, 1);
    expect(convert(arm, payload).status).toBe('applied');
    const expected = outline(arm);
    const saved = await save(arm, bytes);
    const xml = documentXml(saved);
    expect(xml.match(/<w:gridCol /g)).toHaveLength(columns);
    const [, table] = xml.match(/<w:tbl>(.*)<\/w:tbl>/s)!;
    for (const kept of ['<w:hyperlink ', ' DATE ', '<w:footnoteReference ', '<w:numPr>', '<w:b/>', '<w:commentRangeStart ', '<w:commentRangeEnd ', '<w:commentReference ']) {
      expect([payload, kept, table!.split(kept).length - 1]).toEqual([payload, kept, 1]);
    }
    for (const kept of ['<w:bookmarkStart ', '<w:bookmarkEnd ']) expect([payload, kept, xml.split(kept).length - 1]).toEqual([payload, kept, 1]);
    const reopened = await open(saved);
    expect(outline(reopened)).toEqual(expected);
    expect(documentXml(await save(reopened, saved))).toBe(xml);
  }
}, TIMEOUT);

test('a refused conversion names its reason and leaves the text', async () => {
  const table = `<w:tbl><w:tblGrid><w:gridCol w:w="3000"/></w:tblGrid><w:tr><w:tc><w:tcPr/>${paragraph(run('cell'))}</w:tc></w:tr></w:tbl>`;
  const arm = await open(source(paragraph(run('a;b')) + table + paragraph(run('c')) + paragraph(run('s'), '<w:sectPr/>')));
  const before = arm.engine.storySegments('body');
  const refuses = (payload: Parameters<typeof convert>[1], reason: string) =>
    expect(convert(arm, payload)).toMatchObject({ status: 'refused', reason });
  select(arm, 1, 1, 0);
  refuses({}, 'text-selection-required');
  select(arm, 1, 1, 3);
  for (const separator of ['', ';;', '\n']) refuses({ separator }, 'invalid-payload');
  for (const columns of [0, 1.5, 64]) refuses({ columns }, 'invalid-table-size');
  refuses({ suggesting: { name: 'W', date: '2026-01-01' } }, 'unsupported-suggesting');
  select(arm, 1, 2, 1);
  refuses({}, 'table-in-selection');
  select(arm, 2, 3, 1);
  refuses({}, 'unsupported-content');
  expect(arm.engine.storySegments('body')).toEqual(before);
}, TIMEOUT);
