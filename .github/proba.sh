export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > wasm.log 2>&1; echo "wasm $?"; tail -2 wasm.log
Y=packages/docx/src/yrs; P=packages/docx-react/src/components
T="$Y/residentCommandTableSelection.test.ts $P/DocxEditor/peerless/tableSelect.test.ts $P/DocxEditor/peerless/PeerlessPagedEditor.integration.test.tsx $P/toolbar/ToolbarOverflow.test.tsx"
cat > $Y/zzpointer.test.ts <<'ZZ'
import { afterEach, beforeAll, expect, test } from 'bun:test';
import { TIMEOUT, closeCommandEngines, openCommandEngine } from './residentCommandTestSupport';
import { rezipContainer, unzipContainer, preloadOpcWasm } from '../wasm/opc';
import { readFileSync } from 'node:fs';
import { applyFrameDelta, decodeFrameDelta } from '../layout/render/frameDelta';
import { readResidentFrameGeometry } from './residentObjectGeometry';
import { buildResidentRegionLayoutRequest } from '../editor/computeLayout';
import * as display from '../layout/render/rustDisplayList';
import { createDisplayListQueries } from '../layout/render/displayListQueries';
import { createYrsSession } from './index';
import { tableSelectAt, tableSelectFragments } from '../../../docx-react/src/components/DocxEditor/peerless/tableSelect';
afterEach(() => closeCommandEngines());
const load = (p: string) => new Uint8Array(readFileSync(p));
beforeAll(async () => { await preloadOpcWasm(load('packages/docx/src/wasm/generated/opc/ooxml_opc_bg.wasm')); await (display as any).loadRustDisplayListQueryEngine(); });
const p = (t: string) => `<w:p><w:r><w:t>${t}</w:t></w:r></w:p>`;
const c = (t: string, inner = '') => `<w:tc><w:tcPr><w:tcW w:w="3000" w:type="dxa"/></w:tcPr>${inner}${p(t)}</w:tc>`;
const B = ['top', 'left', 'bottom', 'right', 'insideH', 'insideV'].map((s) => `<w:${s} w:val="single" w:sz="4" w:space="0" w:color="000000"/>`).join('');
const tbl = (rows: string[], w = 3000) => `<w:tbl><w:tblPr><w:tblBorders>${B}</w:tblBorders></w:tblPr><w:tblGrid><w:gridCol w:w="${w}"/><w:gridCol w:w="${w}"/></w:tblGrid>${rows.map((r) => `<w:tr>${r}</w:tr>`).join('')}</w:tbl>`;
const NS = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"';
function docx(body: string, header: string | null) {
  const t = (s: string) => new TextEncoder().encode(s);
  const R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const M = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
  return rezipContainer({
    '[Content_Types].xml': t(`<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="${M}.document.main+xml"/><Override PartName="/word/header1.xml" ContentType="${M}.header+xml"/></Types>`),
    '_rels/.rels': t(`<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="d" Type="${R}/officeDocument" Target="word/document.xml"/></Relationships>`),
    'word/_rels/document.xml.rels': t(`<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rIdH1" Type="${R}/header" Target="header1.xml"/></Relationships>`),
    'word/header1.xml': t(`<w:hdr ${NS}>${header ?? p('')}</w:hdr>`),
    'word/document.xml': t(`<w:document ${NS}><w:body>${body}<w:sectPr>${header ? '<w:headerReference w:type="default" r:id="rIdH1"/>' : ''}<w:pgSz w:w="12240" w:h="15840"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="720" w:footer="720" w:gutter="0"/></w:sectPr></w:body></w:document>`),
  });
}
async function open(body: string, header: string | null) {
  const arm = await openCommandEngine([], { bytes: docx(body, header) });
  const { document } = (await createYrsSession({ clientId: 97901 })).openDocx(docx(body, header), true);
  const font = arm.engine.registerFont(load('crates/ooxml-text/tests/fonts/LiberationSans-Regular.ttf'));
  const request = buildResidentRegionLayoutRequest(document, 24, {}) as any;
  request.measurement = { defaults: { fontSize: 11, fontFamily: 'Liberation Sans' } }; void font;
  arm.engine.layoutDocumentWithRegionsRetained(JSON.stringify(request));
  const frame = applyFrameDelta(null, decodeFrameDelta(arm.engine.buildDisplayListFrame(JSON.stringify({ headersFooters: JSON.parse((arm.engine as any).retainedHeadersFootersJson() ?? 'null') }), 0)));
  const objects = await readResidentFrameGeometry(arm.engine, frame, null, 1);
  const geometry = { documentVersion: objects.version, frameEpoch: objects.frameEpoch, layoutRevision: 1, objects } as any;
  const page = frame.displayList.pages[0]! as any;
  const queries = createDisplayListQueries({ pages: [page] } as any, display.loadedRustDisplayListQueryEngine()!);
  const lineAt = (x: number, y: number) => () => { const hit = queries.hitTestRegions(0, x, y); if (hit?.region !== 'body' || hit.pos === null) return null;
    const r = queries.caretRect(hit.pos); return r && r.height > 0 && y >= r.y && y < r.y + r.height ? { x: r.x, y: r.y, height: r.height } : null; };
  const fragments = tableSelectFragments(geometry, new Set([0]));
  const textOf = (handle: string) => { const o = objects.objects.find((e) => e.handle === handle)!; return arm.engine.paragraphs(o.story).at(-1)!.text; };
  const at = (x: number, y: number) => { const r = tableSelectAt(fragments, 0, x, y, 1, page.contentBounds?.x, lineAt(x, y)); return r && queries.hitTestRegions(0, x, y)?.region === 'body' && `${r.target} of ${r.table} at cell ${textOf(r.cell)}`; };
  return { arm, page, queries, fragments, at, objects };
}
test('header text above a table', async () => {
  const { page, queries, fragments, at } = await open(tbl([c('A') + c('B'), c('C') + c('D')]) + p('y'), Array.from({ length: 8 }, (_, i) => `<w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/></w:pPr><w:r><w:t>Header line ${i + 1}</w:t></w:r></w:p>`).join(''));
  const f = fragments[0]!;
  const keys = Object.keys(page).join(',');
  const runs = (page.header?.primitives ?? []).filter((q: any) => q.kind === 'text');
  console.log('page keys', keys); console.log('table top', f.top, 'content', JSON.stringify(page.contentBounds), 'last header run', JSON.stringify(runs.at(-1))?.slice(0, 260), 'header band', page.header?.y, page.header?.height);
  const x = f.left + 20;
  for (const dy of [0.5, 1, 2, 3, 4, 5, 6, 7, 12]) { const y = f.top - dy; const hit = queries.hitTestRegions(0, x, y); const r = hit?.pos != null ? queries.caretRect(hit.pos) : null;
    console.log('press', dy, 'px above the table:', at(x, y), '| hit', hit?.region, hit?.pos, 'caret', r && [r.y, r.height]); }
}, TIMEOUT);
test('no header, dead strip', async () => {
  const { queries, fragments, at } = await open(p('x') + tbl([c('A') + c('B'), c('C') + c('D')]) + p('y'), null); const f = fragments[0]!; const x = f.left + 60;
  for (let dy = -4; dy <= 8; dy += 1) { const hit = queries.hitTestRegions(0, x, f.top - dy); const r = hit?.pos != null ? queries.caretRect(hit.pos) : null; console.log('strip', dy, at(x, f.top - dy), 'caret', r && [Math.round(r.y * 10) / 10, Math.round(r.height * 10) / 10], 'top', Math.round(f.top * 10) / 10); }
}, TIMEOUT);
test('nested in a content control', async () => {
  for (const [name, inner] of [['plain', tbl([c('N1') + c('N2'), c('N3') + c('N4')], 1200)], ['control', `<w:sdt><w:sdtPr/><w:sdtContent>${tbl([c('N1') + c('N2'), c('N3') + c('N4')], 1200)}</w:sdtContent></w:sdt>`]] as const) {
    const { fragments, at } = await open(p('x') + tbl([c('A', inner) + c('B'), c('C') + c('D')]) + p('y'), null);
    console.log(name, fragments.map((f) => [f.table, f.depth, !!f.host, Math.round(f.left), Math.round(f.top), Math.round(f.bottom)]));
    const n = fragments.find((f) => f.table !== 'body#0'); if (!n) continue;
    console.log(' page margin beside the outer row:', at(40, n.top + 10), '| just left of the nested table:', at(n.left - 2, n.top + 10));
  }
}, TIMEOUT);
void expect; void unzipContainer;
ZZ
echo "== WITH FIX"; bun test --isolate $T > a.log 2>&1; grep -vE '^\(pass\)' a.log | cut -c1-900 | tail -90
echo "== REAL LAYOUT"; bun test --isolate $Y/zzpointer.test.ts 2>&1 | grep -E "^press|^strip|^ page|pass|fail|error" | cut -c1-200
echo "== REACT TSC"; (cd packages/docx && bun x tsc --noEmit | tail -5); (cd packages/docx-react && bun x tsc --noEmit | tail -5)
echo "== API"; bun scripts/api-surface.ts --check docx 2>&1 | tail -30
echo "== WITHOUT FIX"
git checkout db9bbf0605 -- $(git diff --name-only db9bbf0605 HEAD -- packages | grep -v '\.test\.')
bun test --isolate $T > b.log 2>&1; grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' b.log
echo "== TRIAL MERGE WITH MAIN"
git fetch -q https://github.com/openooxml/betteroffice.git 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa
cp $Y/zzpointer.test.ts zz.keep; git reset -q --hard; git checkout -q -f 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa || exit 1
git -c user.name=t -c user.email=t@example.com merge -q --no-edit 6cfcdc6929 2>&1 | tail -3; git log --oneline -1
bun install --frozen-lockfile > /dev/null 2>&1; bun run build:docx-wasm > wasm2.log 2>&1; echo "wasm $?"
cp zz.keep $Y/zzpointer.test.ts
bun test --isolate $T $P/DocxEditor/peerless/tableResize.test.ts > c.log 2>&1; grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' c.log
bun test --isolate $Y/zzpointer.test.ts 2>&1 | grep -E "^press|^strip|^ page|pass|fail|error" | cut -c1-200
rm $Y/zzpointer.test.ts; (cd packages/docx && bun x tsc --noEmit | tail -5); (cd packages/docx-react && bun x tsc --noEmit | tail -5); echo "tsc done"
