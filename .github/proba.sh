cat > packages/docx/src/yrs/idProbe.test.ts <<'EOF_TS'
import { beforeAll, it } from 'bun:test';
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
beforeAll(() => preloadEditWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/edit/docx_edit_bg.wasm')))), 30000);
it('an untouched line in a whole write, with and without an ID', async () => {
  const p = (t: string) => `<w:p><w:r><w:t>${t}</w:t></w:r></w:p>`;
  for (const between of ['<!-- between -->', '<!-- a--b -->']) for (const id of ['', ' w14:paraId="1A2B3C02"']) {
    const line = `<w:p${id}><w:r><w:t>Onex</w:t></w:r><w:hyperlink w:anchor="a"><w:r><w:t>Li</w:t></w:r><w:ins w:id="9" w:author="A" w:date="2026-01-01T00:00:00Z"><w:r><w:t>nk</w:t></w:r></w:ins></w:hyperlink><w:r><w:t>Two</w:t></w:r></w:p>`;
    const session = await createYrsSession({ clientId: 3 });
    session.openDocx(new Uint8Array(rezipPartsToArrayBuffer(new Map(Object.entries({
      '[Content_Types].xml': `<Types xmlns="${P}content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="${D}document.main+xml"/></Types>`,
      '_rels/.rels': `<Relationships xmlns="${P}relationships"><Relationship Id="d" Type="${R}/officeDocument" Target="word/document.xml"/></Relationships>`,
      'word/document.xml': `<w:document xmlns:w="${W}" xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"><w:body>${p('First')}${between}${line}${p('Last')}<w:sectPr/></w:body></w:document>`,
    }).map(([n, x]) => [n, toBytes(x)])))), true);
    session.splitParagraph({ story: 'body', paraId: session.paragraphs('body')[0]!.paraId, offset: 2 });
    const { bytes } = await saveYrsDocx(session, { updateModifiedDate: false });
    const xml = new TextDecoder().decode(unzipContainer(bytes)['word/document.xml']);
    console.log(`IDPROBE ${between} id=${id !== ''} words=${xml.replace(/<!--.*?-->/g, '').replace(/<[^>]*>/g, '')}`);
    session.destroy();
  }
});
EOF_TS
r=0
step() { echo "=== $*"; "$@"; s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
step bun run build:docx-wasm --parity
step bun run build:xlsx-wasm
step bun run build:pptx-wasm
step bun run build:agents
step bun test packages/docx/src/yrs/unusualXmlSave.test.ts
step bun test packages/docx/src/yrs/idProbe.test.ts
step bun test --isolate packages/agents/test
step cargo test --locked --no-fail-fast -p betteroffice-docx --all-features
echo "=== MAIN a8809b2b65"
git checkout -q a8809b2b65 -- crates packages bindings
bun run build:docx-wasm --parity > b.log 2>&1 || { tail -20 b.log; echo "RESULT main build failed"; }
bun test packages/docx/src/yrs/idProbe.test.ts
exit $r
