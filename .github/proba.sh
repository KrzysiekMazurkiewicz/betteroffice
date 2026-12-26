
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
Y=packages/docx/src/yrs; T=crates/docx-edit/src/ops/table.rs
cat > $Y/shadeFuzz.test.ts <<'TS'
import { afterEach, expect, test } from 'bun:test';
import { closeCommandEngines, execute, openCommandEngine, selection } from './residentCommandTestSupport';
import { unzipContainer } from '../wasm/opc';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
type Arm = Awaited<ReturnType<typeof openCommandEngine>>;
const p = (t: string, m = '') => `<w:p><w:r><w:t>${t}</w:t></w:r>${m}</w:p>`;
const c = (inner: string, pr = '') => `<w:tc><w:tcPr>${pr}</w:tcPr>${inner}</w:tc>`;
const tr = (cells: string) => `<w:tr>${cells}</w:tr>`;
const tbl = (rows: string, cols = 2, pr = '') => `<w:tbl><w:tblPr>${pr}</w:tblPr><w:tblGrid>${'<w:gridCol w:w="2000"/>'.repeat(cols)}</w:tblGrid>${rows}</w:tbl>`;
const cmd = (arm: Arm, kind: string, payload: object) => ({ session: 'd1-worker', incarnation: 1, seq: ++arm.seq, basis: { epoch: 1, version: arm.version }, kind, payload }) as never;
const pay = (arm: Arm) => arm.engine.tablePayload('body', 0) as any;
const text = (arm: Arm, story: string) => arm.engine.paragraphs(story).map((x) => x.text).join('\n');
const at = (arm: Arm, t: string) => { const story = arm.engine.geometryReader.storyIds().find((s) => s.includes(':t') && arm.engine.paragraphs(s)[0]?.text === t)!; execute(arm, cmd(arm, 'select', { selection: selection(arm.engine.paragraphs(story)[0]!.paraId, 0, 0, story) })); };
const sort = (arm: Arm, patch: object = {}) => execute(arm, cmd(arm, 'setTableProperties', { op: 'sort', patch: { header: false, rows: 'all', language: 'pl', keys: [{ column: 0, direction: 'ascending' }], ...patch } })) as any;
async function save(arm: Arm) { const saved = new Uint8Array(await arm.engine.save(arm.bytes.slice(), arm.hostJson ?? '', undefined, [], { full: false })); return { saved, xml: new TextDecoder().decode(unzipContainer(saved)['word/document.xml']) }; }
afterEach(closeCommandEngines);
let seed = 1; const rnd = (n: number) => { seed = (Math.imul(seed, 1103515245) + 12345) & 0x7fffffff; return (seed >> 8) % n; };
const pick = <X,>(a: X[]) => a[rnd(a.length)]!;
const shd = (f: string) => `<w:shd w:val="clear" w:color="auto" w:fill="${f}"/>`;
const show = (n: string, v: unknown) => console.log(`### ${n}\n${typeof v === 'string' ? v : JSON.stringify(v)}`);
// the own shading of every row in the saved file, by its first text
const own = (xml: string) => [...xml.matchAll(/<w:tr[ >].*?<\/w:tr>/gs)].map(m => [/<w:t(?: [^>]*)?>([^<]*)/.exec(m[0])?.[1] || '', ...[...m[0].matchAll(/<w:tc>.*?<\/w:tc>/gs)].map(x => /<w:shd[^>]*w:fill="([^"]*)"/.exec(x[0])?.[1] ?? '-')].join(':'));
const live = (a: Arm) => pay(a).rows.map((r: any) => [text(a, r.cells[0].story), ...r.cells.map((x: any) => x.tcPr?.backgroundColor ?? '-')].join(':'));

test('own shading follows its row, in the file and on the screen', async () => {
  const res: Record<string, number> = {}; const add = (k: string) => { res[k] = (res[k] ?? 0) + 1; };
  for (let k = 1; k <= 200; k++) {
    seed = k * 7919; const style = rnd(2) === 1, mode = k % 4;
    const parts = style ? ['firstRow', 'lastRow', 'band1Horz', 'band2Horz'].filter(() => rnd(2)).map((type, i) => `<w:tblStylePr w:type="${type}"><w:tcPr>${shd(`${i + 1}${i + 1}DDEE`)}</w:tcPr></w:tblStylePr>`).join('') : '';
    const styles = `<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:style w:type="table" w:styleId="S"><w:name w:val="S"/><w:tblPr><w:tblStyleRowBandSize w:val="1"/></w:tblPr>${parts}</w:style></w:styles>`;
    const n = 3 + rnd(3), cols = 1 + rnd(2), names = Array.from({ length: n }, (_, i) => String.fromCharCode(97 + ((i * 3 + k) % 7)) + i);
    const fills = names.map(() => Array.from({ length: cols }, () => rnd(2) ? 'FF0000' : '-'));
    const arm = await openCommandEngine([], { stylesXml: styles, bodyXml: p('Before') + tbl(names.map((x, i) => tr(fills[i]!.map((f, j) => c(p(j ? `${x}${j}` : x), f === '-' ? '' : shd(f))).join(''))).join(''), cols, `<w:tblStyle w:val="S"/><w:tblLook w:val="0060"/>`) + p('After') });
    const want = names.map((x, i) => [x, ...fills[i]!].join(':')).sort(); const good = (x: string) => JSON.stringify(own(x).filter(r => !r.startsWith(':')).sort()) === JSON.stringify(want);
    at(arm, names[0]!);
    if (mode === 1) (arm.engine as any).insertRow({ story: 'body', tableIndex: 0, row: 1, column: 0 }, 'below');
    if (mode === 2) (arm.engine as any).insertRow({ story: 'body', tableIndex: 0, row: 0, column: 0 }, 'above');
    const again = async () => { const s = await save(arm); const b = await openCommandEngine([], { bytes: s.saved }); return { xml: s.xml, live: live(b) }; };
    const label = `${['opened', 'below', 'above', 'opened'][mode]} ${style ? 'styled' : 'plain'}`;
    const l1 = live(arm), b1 = await again(); add(`${label} before sort: file ${good(b1.xml) ? 'right' : 'WRONG'}, screen ${JSON.stringify(l1) === JSON.stringify(b1.live) ? 'same' : 'differs'}`);
    const r = sort(arm); const l2 = live(arm), b2 = await again();
    const ok = good(b2.xml), same = JSON.stringify(l2) === JSON.stringify(b2.live);
    add(`${label} ${JSON.stringify(l1) === JSON.stringify(b1.live) ? 'same' : 'differing'} before, after ${r.status}: file ${ok ? 'right' : 'WRONG'}, screen ${same ? 'same' : 'differs'}`);
    closeCommandEngines();
  }
  show('SHADING', res);
}, 300_000);

TS
round() { echo "== $1"; cargo test --locked -p betteroffice-docx-edit --lib ops::table 2>&1 | grep -E '^test .*FAILED|^test result|^error|panicked' -A4 | head -40
bun run build:docx-wasm > build.log 2>&1; echo "build $?"
bun test --isolate $Y/residentCommandTables.test.ts 2>&1 | grep -vE '^\(pass\)' | cut -c1-300 | tail -90
bun test --isolate $Y/shadeFuzz.test.ts 2>&1 | grep -E 'SHADING|^\{|pass|fail' | sed 's/,"/\n"/g'; }
round "with the change"
python3 - <<'P'
import re
p='crates/docx-edit/src/ops/table.rs'; s=open(p).read()
a=s.index("    // The rest tells the cell's own shading"); b=s.index("    cell\n}",a)
open(p,'w').write(s[:a]+'    cell.tc_pr.remove("_originalFormatting");\n'+s[b:])
P
round "without the change"
