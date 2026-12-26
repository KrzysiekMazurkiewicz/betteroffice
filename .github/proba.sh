export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
OLD=3d1aff3828
J=packages/docx/src/yrs; C=packages/docx-react/src/components; K=$C/DocxEditor; F=crates/docx-edit/src/ops/table.rs
t() { for f in $J/residentCommandTables.test.ts $J/trackedRowPairSaves.test.ts $K/inThreadTableSuggestions.test.tsx $K/peerless/shellController.test.ts $K/peerless/workerObjectMenu.test.tsx $C/toolbar/HostToolbar.test.tsx; do echo "-- $f"; bun test --isolate $f 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)|^Expected|^Received|^error|test\.tsx?:[0-9]+:" | awk '!s[$0]++' | cut -c1-200 | head -30; done; }
rs() { cargo test --locked -p betteroffice-docx-edit --lib -- ops::table:: 2>&1 | grep -E "FAILED|suggested_.*ok|deleting_every.*ok|panicked|^error|test result" -A2; }
w() { bun run build:docx-wasm > /tmp/w.log 2>&1; echo "wasm $?"; }
echo "=== FIX"; cargo fmt --all --check; echo "fmt $?"; rs; w; bun scripts/api-surface.ts --check docx 2>&1 | tail -15; t
for p in docx docx-react; do (cd packages/$p && bun x tsc --noEmit 2>&1 | head -12; echo "tsc $p done"); done
cat > $J/zzperm.test.ts <<'T'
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
    else s.deleteTable(at, { name: 'A', date: '2026-01-01T00:00:00Z' });
    if (how === 'accept') s.acceptChange({ revisionId: s.listRevisions()[0]!.revisionId });
    try {
      const saved = await saveYrsDocx(s) as any;
      console.log('PERM', name, '|', how, '|', short(new TextDecoder().decode(unzipContainer(saved.bytes)['word/document.xml'])), '|', JSON.stringify(saved.structureDropped ?? null));
    } catch (e) { console.log('PERM', name, how, 'ERR', String(e)); }
    s.destroy();
  }
}, 60000);
T
bun test --isolate $J/zzperm.test.ts 2>&1 | grep -E "PERM|rror" | cut -c1-600; rm $J/zzperm.test.ts
echo "=== WITHOUT FIX"
git show HEAD:$F > /tmp/new.rs; git show $OLD:$F > /tmp/old.rs
python3 - <<'P'
k='#[cfg(test)]\nmod tests {'
o=open('/tmp/old.rs').read(); n=open('/tmp/new.rs').read()
assert o.count(k)==1==n.count(k)
open('crates/docx-edit/src/ops/table.rs','w').write(o[:o.index(k)]+n[n.index(k):])
P
git checkout -q $OLD -- $J/residentCommandTables.ts $J/storyPlainText.ts $K/PagedEditor.tsx $K/yrsCommands.ts $K/peerless/shellController.ts $K/peerless/useWorkerContextMenu.tsx $C/toolbar/activation.ts $C/toolbar/ToolbarCommand.tsx
rs; w; t
