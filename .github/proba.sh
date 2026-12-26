export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
OLD=3d1aff3828; BASE=fd355bc84e; NEW=$(git rev-parse HEAD)
J=packages/docx/src/yrs; K=packages/docx-react/src/components/DocxEditor; F=crates/docx-edit/src/ops/table.rs
TS="$J/residentCommandTables.test.ts $J/trackedRowPairSaves.test.ts $J/residentTableUnavailable.worker.test.ts $K/inThreadTableSuggestions.test.tsx $K/peerless/shellController.test.ts packages/docx-react/src/commands/commandGating.test.ts"
t() { for f in $TS; do echo "-- $f"; bun test --isolate $f 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)|^Expected|^Received|^error|^[-+] |test\.tsx?:[0-9]+:" | awk '!s[$0]++' | cut -c1-200 | head -40; done; }
rs() { cargo test --locked -p betteroffice-docx-edit --lib -- ops::table:: unavailable_tables session::tests > /tmp/r.log 2>&1; echo "rust $?"; grep -E "FAILED|suggested_.*ok|panicked|^error|test result" -A6 /tmp/r.log | head -60; }
w() { bun run build:docx-wasm > /tmp/w.log 2>&1; local e=$?; echo "wasm $e"; [ $e = 0 ] || tail -40 /tmp/w.log; }
extra() { cp /tmp/perm.ts $J/zzperm.test.ts; cp /tmp/ids.ts $J/zzids.test.ts; for z in perm ids; do bun test --isolate $J/zz$z.test.ts 2>&1 | grep -E "PERM|IDS|rror" | cut -c1-700; done; rm $J/zzperm.test.ts $J/zzids.test.ts; }
splice() { python3 - <<'P'
k='#[cfg(test)]\nmod tests {'
o=open('/tmp/old.rs').read(); n=open('/tmp/new.rs').read()
assert o.count(k)==1==n.count(k)
open('crates/docx-edit/src/ops/table.rs','w').write(o[:o.index(k)]+n[n.index(k):])
P
}
at() { git checkout -q $1 -- crates packages bindings; git show $NEW:$F > /tmp/new.rs; git show $1:$F > /tmp/old.rs; splice; git checkout -q $NEW -- $TS; }
cat > /tmp/perm.ts <<'T'
import { beforeAll, test } from 'bun:test';
import { toBytes } from '../docx/rezip/parts';
import { rezipContainer, unzipContainer } from '../wasm/opc';
import { createYrsSession, saveYrsDocx } from './index';
import { preloadEngines } from './renderPngTestSupport';
beforeAll(preloadEngines, 30_000);
const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main', R = 'http://schemas.openxmlformats.org';
const S = '<w:permStart w:id="7" w:edGrp="everyone"/>', E = '<w:permEnd w:id="7"/>';
const r = (t: string) => `<w:r><w:t>${t}</w:t></w:r>`, p = (t: string) => `<w:p>${t}</w:p>`;
const T = `<w:tbl><w:tblGrid><w:gridCol w:w="2400"/></w:tblGrid><w:tr><w:tc>${p(r('Cell'))}</w:tc></w:tr></w:tbl>`;
const cases: Record<string, string> = {
  'inside both paragraphs': p(r('One') + S + r('Two')) + T + p(r('Three') + E + r('Four')) + p(r('Last')),
  'start in the paragraph, end in body': p(S + r('Two')) + T + p(r('Three')) + E + p(r('Last')),
  'body level around table and paragraph': p(r('One')) + S + T + p(r('Three')) + E + p(r('Last')),
  'body level around both paragraphs': S + p(r('One')) + T + p(r('Three')) + E + p(r('Last')),
  'body level around the table only': p(r('One')) + S + T + E + p(r('Three')) + p(r('Last')),
  'start body level before table, end inside next': p(r('One')) + S + T + p(r('Three') + E) + p(r('Last')),
};
const file = (body: string) => rezipContainer({
  '[Content_Types].xml': toBytes(`<Types xmlns="${R}/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>`),
  '_rels/.rels': toBytes(`<Relationships xmlns="${R}/package/2006/relationships"><Relationship Id="d" Type="${R}/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>`),
  'word/document.xml': toBytes(`<w:document xmlns:w="${W}"><w:body>${body}<w:sectPr/></w:body></w:document>`) });
const short = (xml: string) => [...xml.matchAll(/<w:(permStart|permEnd|p|tbl)\b[^>]*>|<\/w:(p|tbl)>|<w:t\b[^>]*>([^<]*)/g)].map(m => m[3] ?? (m[1] ? (m[1][0] === 'p' && m[1].length > 1 ? m[1] : `<${m[1]}>`) : `</${m[2]}>`)).join(' ');
test('perm', async () => {
  for (const [name, body] of Object.entries(cases)) for (const how of ['edit', 'direct', 'mark', 'accept']) {
    const s = await createYrsSession({ clientId: 5 });
    s.openDocx(file(body), true);
    const at = { story: 'body', tableIndex: 0 };
    if (how === 'edit') s.insertText({ story: 'body', paraId: s.paragraphs('body')[0]!.paraId, offset: 0 }, 'x');
    else if (how === 'direct') s.deleteTable(at);
    else s.deleteRow({ anchor: { ...at, row: 0, column: 0 }, head: { ...at, row: 0, column: 0 } }, { name: 'A', date: '2026-01-01T00:00:00Z' });
    if (how === 'accept') s.acceptChange({ revisionId: s.listRevisions()[0]!.revisionId });
    try {
      const saved = await saveYrsDocx(s) as any;
      console.log('PERM', name, '|', how, '|', short(new TextDecoder().decode(unzipContainer(saved.bytes)['word/document.xml'])), '|', JSON.stringify(saved.structureDropped ?? null));
    } catch (e) { console.log('PERM', name, how, 'ERR', String(e)); }
    s.destroy();
  }
}, 60000);
T
cat > /tmp/ids.ts <<'T'
import { beforeAll, test } from 'bun:test';
import { toBytes } from '../docx/rezip/parts';
import { rezipContainer, unzipContainer } from '../wasm/opc';
import { createYrsSession, saveYrsDocx } from './index';
import { preloadEngines } from './renderPngTestSupport';
beforeAll(preloadEngines, 30_000);
const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main', R = 'http://schemas.openxmlformats.org';
const S = '<w:permStart w:id="7" w:edGrp="everyone"/>', E = '<w:permEnd w:id="7"/>';
const r = (t: string) => `<w:r><w:t>${t}</w:t></w:r>`, p = (t: string) => `<w:p>${t}</w:p>`;
const file = (body: string) => rezipContainer({
  '[Content_Types].xml': toBytes(`<Types xmlns="${R}/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>`),
  '_rels/.rels': toBytes(`<Relationships xmlns="${R}/package/2006/relationships"><Relationship Id="d" Type="${R}/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>`),
  'word/document.xml': toBytes(`<w:document xmlns:w="${W}"><w:body>${body}<w:sectPr/></w:body></w:document>`) });

const G = `<w:tbl><w:tblGrid><w:gridCol w:w="2400"/></w:tblGrid>${['A', 'B', 'C'].map(t => `<w:tr><w:tc>${p(r(t))}</w:tc></w:tr>`).join('')}</w:tbl>`;
const who = (name: string) => ({ name, date: '2026-01-01T00:00:00Z' });
const at = { story: 'body', tableIndex: 0 }, c = (row: number) => ({ ...at, row, column: 0 });
const steps: Record<string, (s: any) => void> = {
  'delete all rows': s => s.deleteRow({ anchor: c(0), head: c(2) }, who('Ada')),
  'delete two rows': s => s.deleteRow({ anchor: c(0), head: c(1) }, who('Ada')),
  'row by row': s => { for (const i of [0, 1, 2]) s.deleteRow({ anchor: c(i), head: c(i) }, who('Ada')); },
  'delete table': s => s.deleteTable(at, who('Ada')),
  'Bob row then Ada all rows': s => { s.deleteRow({ anchor: c(1), head: c(1) }, who('Bob')); s.deleteRow({ anchor: c(0), head: c(2) }, who('Ada')); },
  'text then all rows': s => { const [q] = s.paragraphs('body'); s.deleteRange({ story: 'body', start: { paraId: q.paraId, offset: 0 }, end: { paraId: q.paraId, offset: 3 } }, who('Ada')); s.deleteRow({ anchor: c(0), head: c(2) }, who('Ada')); },
  'text across table': s => { const q = s.paragraphs('body'); s.deleteRange({ story: 'body', start: { paraId: q[0].paraId, offset: 0 }, end: { paraId: q[1].paraId, offset: 4 } }, who('Ada')); },
};
test('ids', async () => {
  for (const [name, step] of Object.entries(steps)) {
    try {
      const s = await createYrsSession({ clientId: 5 });
      s.openDocx(file(p(r('Before')) + G + p(r('Last'))), true);
      step(s);
      const live = s.listRevisions().map((v: any) => v.kind + ':' + v.author);
      const saved = await saveYrsDocx(s) as any;
      const xml = new TextDecoder().decode(unzipContainer(saved.bytes)['word/document.xml']);
      const again = await createYrsSession({ clientId: 6 });
      again.openDocx(saved.bytes, true);
      console.log('IDS', name, '|', live.join(' ') || 'none', '|', [...xml.matchAll(/<w:(del|ins)\b[^>]*>/g)].map(m => m[0].replace(/ w:date="[^"]*"/, '')).join(' '), '| tables', (xml.match(/<w:tbl>/g) ?? []).length, 'text', ['A', 'B', 'C'].filter(t => xml.includes(`>${t}<`)).join(''), '| reopened', again.listRevisions().map((v: any) => v.kind + ':' + v.author).join(' ') || 'none');
    } catch (e) { console.log('IDS', name, 'ERR', String(e)); }
  }
}, 60000);
T
echo "=== FIX"; cargo fmt --all --check; echo "fmt $?"; rs; w; bun scripts/api-surface.ts --check docx 2>&1 | tail -15; t
for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -12; echo "tsc $p done"); done
extra
echo "=== PR HEAD"; at $OLD; rs; w; t; extra
echo "=== MAIN"; at $BASE; rs; w; t; extra
