set -e
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm
cat > packages/docx/src/yrs/probeInserted.test.ts <<'T'
import { expect, test } from 'bun:test';
import { createEmptyDocx } from '../docx/rezip';
import { projectDocxEditState } from './residentCommandEditState';
import { command, execute, openCommandEngine, selection } from './residentCommandTestSupport';
const STYLES = '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Cambria" w:hAnsi="Cambria"/><w:sz w:val="26"/></w:rPr></w:rPrDefault></w:docDefaults><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>';
for (const [name, options] of [['blank', async () => ({ bytes: new Uint8Array(await createEmptyDocx()) })], ['cambria', async () => ({ stylesXml: STYLES })]] as const) test(name, async () => {
  const arm = await openCommandEngine(name === 'blank' ? [] : ['Alpha'], { editState: true, ...(await options()) });
  const body = arm.engine.paragraphs('body')[0]!.paraId;
  const read = (story: string, id: string) => { execute(arm, command(arm, 'select', { selection: selection(id, 0, 0, story) })); const s = projectDocxEditState(arm.engine, arm.state);
    return JSON.stringify([s.toolbar?.fontFamily, s.toolbar?.fontSize, s.effectiveFormatting?.fontFamily, s.effectiveFormatting?.fontSizePt, s.toolbar?.paragraphProperties.defaultTextFormatting]); };
  console.log('PROBE', name, 'body', read('body', body));
  const { createdStoryIds: [story] } = arm.engine.insertTable({ story: 'body', paraId: body, offset: 0 }, 2, 2);
  console.log('PROBE', name, 'cell', read(story!, arm.engine.paragraphs(story!)[0]!.paraId));
  expect(1).toBe(1);
}, 60000);
T
bun test packages/docx/src/yrs/probeInserted.test.ts || true
rm packages/docx/src/yrs/probeInserted.test.ts
bun test packages/docx/src/yrs/residentCommandEditState.test.ts packages/docx/src/yrs/residentToolbarMetadata.test.ts packages/docx/src/yrs/residentSource.test.ts packages/docx-react/src/components/DocxEditor/peerless/toolbarStyles.test.ts
git checkout HEAD -- .
