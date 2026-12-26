export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm >/dev/null 2>&1; echo build $?
bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts 2>&1 | grep -vE "^\(pass\)" | tail -80
echo "=== main sources"
H=$(git rev-parse HEAD); git checkout -q 85350da3d4 -- crates packages; git checkout -q $H -- packages/docx/src/yrs/residentCommandTestSupport.ts
cat > packages/docx/src/yrs/zzmain.test.ts <<'T'
import { afterEach, expect, test } from 'bun:test';
import { TIMEOUT, closeCommandEngines, execute, openCommandEngine, selection } from './residentCommandTestSupport';
import { unzipContainer } from '../wasm/opc';
afterEach(closeCommandEngines);
test('own off survives shading', async () => {
  const c = (t: string, p: string) => `<w:tc><w:tcPr>${p}</w:tcPr><w:p><w:r><w:t>${t}</w:t></w:r></w:p></w:tc>`;
  const bodyXml = `<w:tbl><w:tblGrid><w:gridCol w:w="2000"/></w:tblGrid><w:tr>${c('A', '<w:noWrap w:val="0"/>')}</w:tr></w:tbl><w:p/>`;
  const arm = await openCommandEngine([], { bodyXml });
  const story = arm.engine.geometryReader.storyIds().find((id) => id.includes(':t'))!;
  const paraId = arm.engine.paragraphs(story)[0]!.paraId;
  const run = (kind: string, payload: object) => execute(arm, { session: 'd1-worker', incarnation: 1, seq: ++arm.seq, basis: { epoch: 1, version: arm.version }, kind, payload } as never);
  run('select', { selection: selection(paraId, 0, 0, story) });
  expect(run('setTableCellShading', { color: 'FF0000' }).status).toBe('applied');
  const saved = new Uint8Array(await arm.engine.save(arm.bytes.slice(), arm.hostJson ?? '', undefined, [], { full: false }));
  const xml = new TextDecoder().decode(unzipContainer(saved)['word/document.xml']);
  console.log('EXPORT', xml.match(/<w:tcPr>.*?<\/w:tcPr>/s)?.[0]);
}, TIMEOUT);
T
bun run build:docx-wasm >/dev/null 2>&1; echo build $?
bun test --isolate packages/docx/src/yrs/zzmain.test.ts 2>&1 | tail -30
