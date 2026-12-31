cat > packages/docx/src/yrs/marksProbe.test.ts <<'EOF_TS'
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
const BODIES: Record<string, string> = {
  within: p(r('One')) + p(S(0) + r('Two') + E(0)) + p(r('Three')),
  across: p(r('One') + S(0) + r('and')) + p(r('Two')) + p(r('Three') + E(0)) + p(r('Four')),
  nested: p(S(0) + r('One')) + p(S(1) + r('Two') + E(1)) + p(r('Three') + E(0)) + p(r('Four')),
  between: p(r('One')) + S(0) + p(r('Two')) + '<w:commentRangeEnd w:id="0"/>' + p('<w:r><w:commentReference w:id="0"/></w:r>' + r('Three')) + p(r('Four')),
  breakEnd: p(r('One') + BR) + p(r('Two')) + p(r('Three')),
  breakStart: p(r('One')) + p(BR + r('Two')) + p(r('Three')),
  breaks: p(r('One') + BR) + p(BR + r('Two') + BR) + p(r('Three')),
  both: p(S(0) + r('One') + BR) + p(r('Two') + E(0)) + p(r('Three')),
};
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
it('a comment in front of the body changes nothing about a save', async () => {
  let n = 0; const differs: string[] = []; const plainWorse: string[] = [];
  const bare = (xml?: string) => xml?.replace(/<!-- .*? -->/, '').replace(/ w14:paraId="[^"]*"/g, '').replace(/ (xmlns:w14|xmlns:mc|mc:Ignorable)="[^"]*"/g, '');
  for (const [name, body] of Object.entries(BODIES)) {
    const singles = ACTS.flatMap((act) => [0, 1, 2].map((at) => [act, at] as [string, number]));
    const sets = [...singles.map((s) => [s]), ...singles.flatMap((a) => singles.map((b) => [a, b]))];
    for (const edits of sets) {
      const plain = await run('', body, edits);
      if (plain === undefined) continue;
      const front = await run('<!-- made by a tool -->', body, edits);
      const whole = await run('<!-- a--b -->', body, edits);
      n++;
      const label = `${name} ${edits.map((e) => e.join('')).join('+')}`;
      if (bare(front) !== bare(plain)) differs.push(label);
      if (count(front!) !== count(whole!)) plainWorse.push(`${label}: ours ${count(front!)} whole ${count(whole!)} plain ${count(plain)} source ${count(body)}`);
    }
  }
  console.log(`MARKS cases ${n} differ-from-plain ${differs.length} counts-differ-from-whole ${plainWorse.length}`);
  console.log('MARKS SKIPPED', JSON.stringify(skipped));
  for (const line of differs.slice(0, 15)) console.log('MARKS DIFF', line);
  for (const line of plainWorse.slice(0, 60)) console.log('MARKS COUNT', line);
  expect(differs).toEqual([]);
}, 900000);
EOF_TS
r=0
step() { echo "=== $*"; "$@"; s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
step cargo clippy --locked -p betteroffice-docx --all-targets --all-features -- -D warnings
step cargo test --locked --no-fail-fast -p betteroffice-docx --all-features
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
step bun run build:docx-wasm --parity
export DOCX_CRATE_PARITY_DIR=$RUNNER_TEMP/docx-crate-parity
step bun test bindings/engine-parity/docx-crate-save.test.ts
step cargo test --locked -p betteroffice-docx --test wasm_parity -- --ignored
step bun test --isolate packages/agents
step bun test packages/docx/src/yrs/unusualXmlSave.test.ts
step bun test packages/docx/src/yrs/marksProbe.test.ts
step bun test --isolate packages/docx/src/yrs/projection.depth.test.ts packages/docx/src/yrs/projection.parity.test.ts
python_docx() {
  python3 -m venv "$RUNNER_TEMP/venv" && . "$RUNNER_TEMP/venv/bin/activate" || return 1
  python -m pip install -q --upgrade pip pytest && python -m pip install -q --require-hashes -r scripts/office-quality/requirements-pdfium.txt || return 1
  python -I scripts/python_font_packs.py --out "$RUNNER_TEMP/font-packs" && python -m pip install -q "$RUNNER_TEMP"/font-packs/*.whl || return 1
  MATURIN_PEP517_ARGS="--profile gate" python -m pip install -q --find-links "$RUNNER_TEMP/font-packs" -e bindings/python-docx || return 1
  (cd bindings/python-docx && pytest -q)
}
step python_docx
echo "=== WITHOUT THE FIX (engine of the merge commit); failures expected"
git checkout -q aacb14cb36 -- crates && bun run build:docx-wasm > build2.log 2>&1 || { tail -20 build2.log; echo "RESULT build without fix failed"; }
bun test packages/docx/src/yrs/unusualXmlSave.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)'
exit $r
