import { afterEach, expect, test } from 'bun:test';
import { unzipContainer } from '../docx/wasm';
import type { YrsCellBorders } from './index';
import { TIMEOUT, closeCommandEngines, execute, openCommandEngine, selection } from './residentCommandTestSupport';
import { projectDocxEditState } from './residentCommandEditState';
import type { DocxCommandEnvelope } from './residentCommandProtocol';
import type { TablePayload } from './storyPlainText';
import { withStyle } from './tableStyleSave';

type Arm = Awaited<ReturnType<typeof openCommandEngine>>;

const W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
const paragraph = (text: string) => `<w:p><w:r><w:t>${text}</w:t></w:r></w:p>`;
const cell = (text: string, properties = '') => `<w:tc><w:tcPr>${properties}</w:tcPr>${paragraph(text)}</w:tc>`;
const table = (rows: string[], properties = '') => `<w:tbl>${properties}<w:tblGrid>${'<w:gridCol w:w="2000"/>'.repeat(2)}</w:tblGrid>${rows.map((row) => `<w:tr>${row}</w:tr>`).join('')}</w:tbl>`;
const PLAIN = [cell('A') + cell('B'), cell('C') + cell('D')];

/** `Bands` has a header row, shaded odd bands and a red line between the columns. */
const BANDS = `<w:styles ${W}><w:style w:type="table" w:styleId="Bands"><w:name w:val="Bands"/>` +
  '<w:tblPr><w:tblStyleRowBandSize w:val="1"/><w:tblBorders><w:insideV w:val="single" w:sz="8" w:color="FF0000"/></w:tblBorders></w:tblPr>' +
  [['firstRow', '4472C4'], ['band1Horz', 'D9E2F3']].map(([type, fill]) =>
    `<w:tblStylePr w:type="${type}"><w:tcPr><w:shd w:val="clear" w:color="auto" w:fill="${fill}"/></w:tcPr></w:tblStylePr>`).join('') + '</w:style></w:styles>';

function send(arm: Arm, kind: string, payload: Record<string, unknown>) {
  arm.seq += 1;
  return execute(arm, { session: 'd1-worker', incarnation: 1, seq: arm.seq, basis: { epoch: 1, version: arm.version }, kind, payload } as unknown as DocxCommandEnvelope);
}

const patch = (arm: Arm, properties: Record<string, unknown>) => send(arm, 'setTableProperties', { op: 'patch', patch: properties });
const context = (arm: Arm) => projectDocxEditState(arm.engine, arm.state).tableContext!;
const payload = (arm: Arm) => arm.engine.tablePayload('body', 0) as unknown as TablePayload;

function enter(arm: Arm, text: string): void {
  const story = arm.engine.geometryReader.storyIds().find((id) => id.includes(':t') && arm.engine.paragraphs(id)[0]?.text === text)!;
  expect(send(arm, 'select', { selection: selection(arm.engine.paragraphs(story)[0]!.paraId, 0, 0, story) }).status).toBe('noop');
}

async function open(rows: string[], stylesXml: string, styleId?: string): Promise<Arm> {
  const properties = styleId && `<w:tblPr><w:tblStyle w:val="${styleId}"/><w:tblLook w:val="0420"/></w:tblPr>`;
  const arm = await openCommandEngine([], { bodyXml: paragraph('Before') + table(rows, properties) + paragraph('After'), stylesXml });
  enter(arm, 'A');
  return arm;
}

async function save(arm: Arm) {
  const bytes = new Uint8Array(await arm.engine.save(arm.bytes.slice(), arm.hostJson ?? '', undefined, [], { full: false }));
  const part = (name: string) => new TextDecoder().decode(unzipContainer(bytes)[`word/${name}.xml`]);
  return { bytes, styles: part('styles'), table: part('document').match(/<w:tbl>.*<\/w:tbl>/s)![0] };
}

async function reopen(bytes: Uint8Array): Promise<Arm> {
  const arm = await openCommandEngine([], { bytes });
  enter(arm, 'A');
  return arm;
}

afterEach(closeCommandEngines);

test('a_built_in_style_is_defined_in_the_saved_file_and_shows_the_same_there', async () => {
  const stylesXml = `<w:styles ${W}><w:style w:type="table" w:default="1" w:styleId="NormaleTabelle"><w:name w:val="Normal Table"/></w:style>` +
    '<w:style w:type="table" w:styleId="Tabellenraster"><w:name w:val="Table Grid"/><w:basedOn w:val="NormaleTabelle"/></w:style></w:styles>';
  const line = '<w:tcBorders><w:top w:val="single" w:sz="8" w:space="0" w:color="FF0000"/></w:tcBorders>';
  const arm = await open([cell('A', line) + cell('B'), cell('C') + cell('D')], stylesXml);
  const before = JSON.stringify(payload(arm));

  expect(patch(arm, { styleId: 'GridTable4-Accent1' }).status).toBe('applied');
  expect(context(arm).tableStyleId).toBe('GridTable4-Accent1');
  const saved = await save(arm);
  expect(saved.styles.match(/<w:style [^>]*w:styleId="GridTable4-Accent1".*?<\/w:style>/s)![0])
    .toContain('<w:name w:val="Grid Table 4 Accent 1"/><w:basedOn w:val="NormaleTabelle"/>');
  expect(saved.table).toContain('<w:tblStyle w:val="GridTable4-Accent1"/>');
  expect(saved.table).not.toMatch(/tcBorders|w:shd/);

  const reopened = await reopen(saved.bytes);
  expect(context(reopened).tableStyleId).toBe('GridTable4-Accent1');
  expect(payload(reopened).rows[0]!.cells[0]!.tcPr).toMatchObject({ backgroundColor: '4472C4' });
  expect(patch(reopened, { look: { lastRow: true } }).status).toBe('applied');
  const again = await save(reopened);
  expect(again.styles).toBe(saved.styles);
  expect(again.table).toContain('<w:tblStyle w:val="GridTable4-Accent1"/>');

  expect(send(arm, 'undo', {}).status).toBe('applied');
  expect(JSON.stringify(payload(arm))).toBe(before);
  expect((await save(arm)).styles).toBe(stylesXml);
}, TIMEOUT);

test('a_built_in_style_of_another_id_in_the_file_is_used_and_clearing_removes_the_name', async () => {
  const stylesXml = BANDS.replace('</w:styles>', '<w:style w:type="table" w:styleId="Tabellenraster"><w:name w:val="Table Grid"/></w:style></w:styles>');
  const arm = await open(PLAIN, stylesXml, 'Bands');
  expect(patch(arm, { styleId: 'TableGrid' }).status).toBe('applied');
  expect(context(arm).tableStyleId).toBe('Tabellenraster');
  expect((await save(arm)).styles).toBe(stylesXml);
  expect(patch(arm, { styleId: null }).status).toBe('applied');
  expect(context(arm).tableStyleId).toBeNull();
  const cleared = await save(arm);
  expect(cleared.table).not.toMatch(/w:tblStyle |tcBorders|w:shd/);
  expect(payload(await reopen(cleared.bytes)).rows[0]!.cells[0]!.tcPr?.backgroundColor ?? null).toBeNull();
}, TIMEOUT);

test('a_style_nobody_defines_is_refused_and_changes_nothing', async () => {
  const arm = await open(PLAIN, BANDS, 'Bands');
  const before = JSON.stringify(payload(arm));
  expect(patch(arm, { styleId: 'Missing' })).toMatchObject({ status: 'refused', reason: 'unknown-table-style' });
  for (const wrong of [{ styleId: '' }, { styleId: 1 }, { look: {} }, { look: { firstRow: 1 } }, { look: { header: true } }]) {
    expect(patch(arm, wrong)).toMatchObject({ status: 'refused', reason: 'invalid-payload' });
  }
  expect(JSON.stringify(payload(arm))).toBe(before);
}, TIMEOUT);

test('style_options_save_the_look_and_leave_the_cells_as_they_were', async () => {
  const theme = '<w:shd w:val="clear" w:color="auto" w:fill="F2DCDB" w:themeFill="accent2" w:themeFillTint="33"/>';
  const rows = [
    cell('A', `<w:cnfStyle w:val="100000000000" w:firstRow="1"/>${theme}<w:hideMark/>`) + cell('B', '<w:tcFitText w:val="true"/>'),
    cell('C', theme) + cell('D', '<w:shd w:val="pct20" w:color="FF0000" w:themeColor="accent1" w:fill="FFFFFF"/><w:tcMar><w:left w:w="300" w:type="dxa"/></w:tcMar>'),
  ];
  const arm = await open(rows, BANDS, 'Bands');
  const before = JSON.stringify(payload(arm));
  expect(context(arm)).toMatchObject({ tableStyleId: 'Bands',
    tableLook: { firstRow: true, lastRow: false, firstColumn: false, lastColumn: false, noHBand: false, noVBand: true } });
  expect(patch(arm, { look: { firstRow: false, lastRow: true } }).status).toBe('applied');
  expect(context(arm).tableLook).toEqual({ firstRow: false, lastRow: true, firstColumn: false, lastColumn: false, noHBand: false, noVBand: true });
  const saved = await save(arm);
  expect(saved.table.match(/<w:tblLook [^>]*>/)![0]).toMatch(/(?=.*w:val="0440")(?=.*w:firstRow="0")(?=.*w:lastRow="1")(?=.*w:noVBand="1")/);
  expect([...saved.table.match(/<w:tr>.*?<\/w:tr>/gs)!]).toEqual(rows.map((row) => `<w:tr>${row}</w:tr>`));
  expect(saved.styles).toBe(BANDS);
  expect(send(arm, 'undo', {}).status).toBe('applied');
  expect(JSON.stringify(payload(arm))).toBe(before);
}, TIMEOUT);

test('a_table_keeps_the_name_of_a_style_the_file_does_not_define', async () => {
  const arm = await open(PLAIN, BANDS, 'TableGrid');
  expect(patch(arm, { look: { lastRow: true } }).status).toBe('applied');
  const saved = await save(arm);
  expect(saved.table).toContain('<w:tblStyle w:val="TableGrid"/>');
  expect(saved.table).not.toMatch(/tcBorders|w:shd/);
  expect(saved.styles).toBe(BANDS);
}, TIMEOUT);

test('a_border_like_one_the_style_draws_elsewhere_stays', async () => {
  const arm = await open(PLAIN, BANDS, 'Bands');
  const drawn = payload(arm).rows[0]!.cells[0]!.tcPr!.borders as YrsCellBorders;
  expect(drawn.right).toMatchObject({ style: 'single', size: 8 });
  expect(send(arm, 'setTableBorders', { borders: { top: drawn.right } }).status).toBe('applied');
  expect(patch(arm, { look: { lastRow: true } }).status).toBe('applied');
  expect((await save(arm)).table.match(/<w:tcBorders>.*?<\/w:tcBorders>/gs)).toEqual([
    expect.stringMatching(/^<w:tcBorders><w:top (?=[^>]*w:val="single")(?=[^>]*w:sz="8")[^>]*\/><\/w:tcBorders>$/),
  ]);
}, TIMEOUT);

test('a_cleared_fill_hides_that_of_the_style_after_a_save', async () => {
  const arm = await open(PLAIN, BANDS);
  expect(patch(arm, { styleId: 'Bands' }).status).toBe('applied');
  expect(send(arm, 'setTableCellShading', { color: null }).status).toBe('applied');
  expect(context(arm)).not.toHaveProperty('cellBackgroundColor');
  const saved = await save(arm);
  expect(saved.table.match(/<w:shd [^>]*>/g)).toEqual(['<w:shd w:val="clear" w:fill="auto"/>']);
  const fills = payload(await reopen(saved.bytes)).rows[0]!.cells.map((entry) => entry.tcPr?.backgroundColor ?? null);
  expect(fills).toEqual([null, '4472C4']);
}, TIMEOUT);

test('a_definition_joins_a_styles_part_with_any_prefix', () => {
  const definition = '<w:style w:type="table" w:styleId="Dots"><w:name w:val="Dots"/></w:style>';
  const uri = W.slice(8);
  expect(withStyle(`<w:styles ${W}></w:styles>`, 'Dots', definition)).toBe(`<w:styles ${W}>${definition}</w:styles>`);
  expect(withStyle(`<w:styles ${W}>${definition}</w:styles>`, 'Dots', definition)).toBe(`<w:styles ${W}>${definition}</w:styles>`);
  expect(withStyle(`<x:styles xmlns:x=${uri}/>`, 'Dots', definition))
    .toBe(`<x:styles xmlns:x=${uri}><x:style x:type="table" x:styleId="Dots"><x:name x:val="Dots"/></x:style></x:styles>`);
  expect(withStyle(`<styles xmlns=${uri}></styles>`, 'Dots', definition))
    .toBe(`<styles xmlns=${uri}><w:style ${W} w:type="table" w:styleId="Dots"><w:name w:val="Dots"/></w:style></styles>`);
});
