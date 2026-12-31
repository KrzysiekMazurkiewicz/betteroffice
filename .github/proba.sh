cat > packages/docx/src/yrs/spacesProbe.test.ts <<'EOF_TS'
import { beforeAll, expect, it } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { unzipContainer } from '../docx/wasm';
import { preloadEditWasm } from '../wasm/edit';
import { createYrsSession, saveYrsDocx } from './index';
const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const P = 'http://schemas.openxmlformats.org/package/2006/';
const D = 'application/vnd.openxmlformats-officedocument.wordprocessingml.';
const comments = `<w:comments xmlns:w="${W}">${[0, 1].map((id) => `<w:comment w:id="${id}" w:author="A" w:date="2026-01-01T00:00:00Z"><w:p><w:r><w:t>c${id}</w:t></w:r></w:p></w:comment>`).join('')}</w:comments>`;
const docx = (front: string, body: string) => new Uint8Array(rezipPartsToArrayBuffer(new Map(Object.entries({
  '[Content_Types].xml': `<Types xmlns="${P}content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="${D}document.main+xml"/><Override PartName="/word/comments.xml" ContentType="${D}comments+xml"/></Types>`,
  '_rels/.rels': `<Relationships xmlns="${P}relationships"><Relationship Id="d" Type="${R}/officeDocument" Target="word/document.xml"/></Relationships>`,
  'word/_rels/document.xml.rels': `<Relationships xmlns="${P}relationships"><Relationship Id="c" Type="${R}/comments" Target="comments.xml"/></Relationships>`,
  'word/comments.xml': comments,
  'word/document.xml': `<w:document xmlns:w="${W}">${front}<w:body>${body}<w:sectPr/></w:body></w:document>`,
}).map(([n, x]) => [n, toBytes(x)]))));
const r = (t: string) => `<w:r><w:t>${t}</w:t></w:r>`;
const S = (i: number) => `<w:commentRangeStart w:id="${i}"/>`;
const E = (i: number) => `<w:commentRangeEnd w:id="${i}"/><w:r><w:commentReference w:id="${i}"/></w:r>`;
const BR = '<w:r><w:br w:type="page"/></w:r>';
const p = (x: string) => `<w:p>${x}</w:p>`;
// Each text in an unpreserved `w:t` with an outer space only the model reads right.
const BODIES = (r: (t: string) => string): Record<string, string> => ({
  breakEnd: p(r('One') + BR) + p(r('Two')) + p(r('Three')),
  breakStart: p(r('One')) + p(BR + r('Two')) + p(r('Three')),
  breaks: p(r('One') + BR) + p(BR + r('Two') + BR) + p(r('Three')),
  middle: p(r('One')) + p(r('Two') + BR + r('More')) + p(r('Three')),
  last: p(r('One')) + p(r('Two')) + p(r('Three') + BR),
  both: p(S(0) + r('One') + BR) + p(r('Two') + E(0)) + p(r('Three')),
});
beforeAll(() => preloadEditWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/edit/docx_edit_bg.wasm')))), 30000);
const count = (xml: string) => ['<w:commentRangeStart', '<w:commentRangeEnd', '<w:commentReference', 'w:type="page"'].map((m) => xml.split(m).length - 1).join(',');
const skipped: Record<string, string> = {};
const ACTS = ['type', 'typeEnd', 'bold', 'split', 'merge', 'clear'];
async function run(front: string, body: string, edits: Array<[string, number]>) {
  const session = await createYrsSession({ clientId: 7 });
  try {
    session.openDocx(docx(front, body), true);
    for (const [act, at] of edits) {
      const para = session.paragraphs('body')[at];
      if (!para) return undefined;
      const { paraId, text } = para as { paraId: string; text: string };
      const range = { story: 'body', start: { paraId, offset: 0 }, end: { paraId, offset: text.length } };
      try {
        if (act === 'type') session.insertText({ story: 'body', paraId, offset: 1 }, 'Q');
        if (act === 'typeEnd') session.insertText({ story: 'body', paraId, offset: text.length }, 'Q');
        if (act === 'bold') session.toggleMark(range, { type: 'bold' });
        if (act === 'clear') session.clearFormatting(range);
        if (act === 'split') session.splitParagraph({ story: 'body', paraId, offset: 2 });
        if (act === 'merge') session.mergeParagraphs('body', paraId);
      } catch (error) { skipped[act] = `${error}`.slice(0, 120); return undefined; }
    }
    const { bytes } = await saveYrsDocx(session, { updateModifiedDate: false });
    return new TextDecoder().decode(unzipContainer(bytes)['word/document.xml']);
  } catch (error) { return `ERROR ${error}`; } finally { session.destroy(); }
}
const order = (xml?: string) => xml?.replace(/<w:br w:type="page"\/>/g, '|').replace(/<w:commentRangeStart[^>]*>/g, '(').replace(/<w:commentRangeEnd[^>]*>/g, ')').replace(/<\/w:p>|<w:p\/>/g, '\n').replace(/<[^>]*>/g, '').replace(/ /g, '');
it('writes breaks beside an unpreserved space no worse than a whole write', async () => {
  let n = 0; const neither: string[] = []; const lost: string[] = [];
  const plainBodies = BODIES((t) => `<w:r><w:t xml:space="preserve">${t} </w:t></w:r>`);
  for (const [name, body] of Object.entries(BODIES((t) => `<w:r><w:t>${t} </w:t></w:r>`))) {
    const singles = ['type', 'typeEnd', 'bold', 'split', 'merge'].flatMap((act) => [0, 1, 2].map((at) => [act, at] as [string, number]));
    for (const edits of [...singles.map((s) => [s]), ...singles.flatMap((a) => singles.map((b) => [a, b]))]) {
      const ours = await run('', body, edits);
      if (ours === undefined) continue;
      const whole = await run('<!-- a--b -->', body, edits);
      const plain = await run('', plainBodies[name]!, edits);
      n++;
      const label = `${name} ${edits.map((e) => e.join('')).join('+')}`;
      if (order(ours) !== order(whole) && order(ours) !== order(plain)) neither.push(`${label}: ours ${JSON.stringify(order(ours))} whole ${JSON.stringify(order(whole))} plain ${JSON.stringify(order(plain))}`);
      const c = (x?: string) => count(x!).split(',').map(Number);
      const [o, w, q] = [c(ours), c(whole), c(plain)];
      if (o.some((v, i) => v < Math.min(w[i]!, q[i]!))) lost.push(`${label}: ours ${o} whole ${w} plain ${q}`);
    }
  }
  console.log(`SPACES cases ${n} neither ${neither.length} lost ${lost.length}`, JSON.stringify(skipped));
  for (const line of neither.slice(0, 40)) console.log('SPACES NEITHER', line);
  for (const line of lost.slice(0, 40)) console.log('SPACES LOST', line);
  expect(lost).toEqual([]); expect(neither).toEqual([]);
}, 900000);
EOF_TS
r=0
step() { echo "=== $(date +%T) $*"; "$@"; s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
step cargo fmt --all --check
step cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-edit -p betteroffice-docx -- -D warnings
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off step bun run build:docx-wasm --parity
step git diff --exit-code -- packages/docx/src/wasm/generated
step bun test packages/docx/src/yrs/spacesProbe.test.ts
rm packages/docx/src/yrs/spacesProbe.test.ts
step bun test --isolate packages/docx/src/yrs
step cargo test --locked --no-fail-fast -p betteroffice-docx-parse -p betteroffice-docx-edit
df -h / | tail -1
[ $SECONDS -lt 3000 ] || { echo "OUT OF TIME, extras not run"; exit $r; }
step cargo test --locked --no-fail-fast -p betteroffice-docx --all-features
[ $SECONDS -lt 3400 ] || { echo "OUT OF TIME, mcp not run"; exit $r; }
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
step bun run build:xlsx-wasm
step bun run build:pptx-wasm
step bun run build:agents
step bun test --isolate packages/agents/test/mcp.test.ts
exit $r
