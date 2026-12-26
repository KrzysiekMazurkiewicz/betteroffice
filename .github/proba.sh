CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/tmp/b.log 2>&1 || tail -40 /tmp/b.log
F=packages/docx/src/yrs/residentCommandTableFormulas.test.ts; D=packages/docx/src/yrs/diag.test.ts
sed '/^test(/,$d' $F > $D
cat >> $D <<'T'
import { cellFormula } from './tableFormulaCommand';
const tracked = (content: string) => `<w:ins w:id="7" w:author="W" w:date="2026-01-01T00:00:00Z">${content}</w:ins>`;
const bare = (rows: string[][]) => table(rows).replaceAll(/<w:p><w:r><w:t[^>]*>(?:Before|After)<.*?<\/w:p>/g, '');
for (const [name, body] of [['tracked', tracked(field('=A1*3', '0'))], ['plain', field('=A1*3', '0')]] as const) {
  test(`diag ${name}`, async () => {
    const flat = await open(table([[cell(run('2')), cell(body)]]));
    console.log(name, 'flat', JSON.stringify(update(flat)), shown(flat, 0, 1), JSON.stringify(flat.engine.geometryReader.storySegments(story(flat, 0, 1))));
    const inner = bare([[cell(run('2')), cell(body)]]);
    const arm = await open(table([[cell(run('4')), cell(run('x')).replace('<w:p>', `${inner}<w:p>`)], [cell(run('5')), cell(run('6'))]]));
    const nested = (arm.engine.tablePayload(story(arm, 0, 1), 0) as unknown as TablePayload).rows[0]!.cells[1]!.story;
    const where = selection(arm.engine.paragraphs(nested)[0]!.paraId, 0, 0, nested);
    console.log(name, 'nested', nested, JSON.stringify(send(arm, { op: 'updateFormulas', patch: {} }, where)), JSON.stringify(cellFormula(arm.engine, nested)));
    if (name === 'tracked') console.log((await savedBody(flat)).match(/<w:tr.*<\/w:tr>/s)![0]);
  });
}
test('diag speed', () => {});
T
bun test --isolate $D 2>&1 | cut -c1-3000
bun test --isolate packages/docx-react/src/components/toolbar/tableFormulaMenu.test.tsx 2>&1 | tail -30
cat > /tmp/speed.ts <<'T'
import { TableFormulas } from '/home/runner/work/betteroffice/betteroffice/packages/docx/src/yrs/tableFormula';
for (const rows of [500, 1000, 2000, 4000]) for (const kind of ['balance', 'above']) {
  const table = { rows: Array.from({ length: rows }, (_, row) => ({ cells: [{ story: `v${row}` }, { story: `f${row}` }] })) } as never;
  const code = (row: number) => kind === 'balance' ? (row ? `=B${row}+A${row + 1}` : '=A1') : (row ? '=SUM(ABOVE)+LEFT'.replace('+LEFT', '') : '=A1');
  const formulas = new TableFormulas(table, (story) => story[0] === 'v' ? ['1'] : [{ instruction: code(Number(story.slice(1))), result: '0' }], 'en');
  const start = performance.now(); let last = '';
  for (let row = 0; row < rows; row++) try { last = formulas.calculate(`f${row}`, code(row)); } catch (e) { last = String(e); break; }
  console.log('SPEED', kind, rows, Math.round(performance.now() - start), last);
}
T
bun /tmp/speed.ts; npx --yes tsx /tmp/speed.ts 2>&1 | tail -10
true
