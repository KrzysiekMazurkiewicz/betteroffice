export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
SRC="crates/docx-edit/src/ops/table.rs crates/docx-edit/src/seed.rs packages/docx/src/docx/rezip/createEmpty.ts"
cat > packages/docx-react/src/zzProbe.test.ts <<'T'
import { test, expect } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { getBuiltinTableStyle } from './components/ui/TableStyleGallery';
import { createEmptyDocx } from '../../docx/src/docx/rezip';
import { rezipPartsToArrayBuffer, toBytes } from '../../docx/src/docx/rezip/parts';
import { preloadEditWasm } from '../../docx/src/wasm/edit';
import { preloadOpcWasm, unzipContainer } from '../../docx/src/wasm/opc';
import { createYrsSession, saveYrsDocx } from '../../docx/src/yrs';
const G = resolve(import.meta.dir, '../../docx/src/wasm/generated');
const sides = ['top', 'left', 'bottom', 'right', 'insideH', 'insideV'];
const grid = (color: (side: string) => string) => `<w:style w:type="table" w:styleId="TableGrid"><w:name w:val="Table Grid"/><w:basedOn w:val="TableNormal"/><w:tblPr><w:tblBorders>${sides.map((s) => `<w:${s} w:val="single" w:sz="4" w:color="${color(s)}"/>`).join('')}</w:tblBorders></w:tblPr></w:style>`;
test('probe', async () => {
  await preloadEditWasm(new Uint8Array(readFileSync(`${G}/edit/docx_edit_bg.wasm`)));
  await preloadOpcWasm(new Uint8Array(readFileSync(`${G}/opc/ooxml_opc_bg.wasm`)));
  const grids = { black: grid(() => 'auto'), red: grid(() => 'C00000'), mixed: grid((s) => (s.startsWith('inside') ? '0000C0' : 'C00000')) };
  for (const [name, style] of Object.entries(grids)) for (const id of ['none chosen', 'TableNormal', 'PlainTable1']) {
    const parts = new Map(Object.entries(unzipContainer(new Uint8Array(await createEmptyDocx()))));
    const css = new TextDecoder().decode(parts.get('word/styles.xml')).replace(/<w:style w:type="table" w:styleId="TableGrid">[\s\S]*?<\/w:style>/, '');
    parts.set('word/styles.xml', toBytes(css.replace('</w:styles>', `${style}</w:styles>`)));
    const session = await createYrsSession();
    session.openDocx(new Uint8Array(rezipPartsToArrayBuffer(parts)), true);
    session.insertTable({ story: 'body', paraId: session.paragraphs('body')[0]!.paraId!, offset: 0 } as never, 3, 3);
    const at = (n: number) => ({ story: 'body', tableIndex: 0, row: n, column: n });
    // What the command applyTableStyle does with a preset.
    const borders = getBuiltinTableStyle(id)?.tableBorders;
    if (borders) session.setCellBorders({ anchor: at(0), head: at(2) }, borders as never);
    const cell = (session.yrsBlocksForStory('body') as any[]).find((b) => b.kind === 'table').rows[1].cells[1].borders;
    const xml = new TextDecoder().decode(unzipContainer(new Uint8Array((await saveYrsDocx(session, { updateModifiedDate: false }) as any).bytes))['word/document.xml']);
    console.log(`PROBE ${name} grid, ${id}: middle cell`, ['top', 'right', 'bottom', 'left'].map((s) => (cell?.[s]?.width ? cell[s].color : 'none')).join(' '),
      '| file:', /<w:tblStyle [^>]*>/.exec(xml)?.[0] ?? 'no style', 'cells with borders', (xml.match(/<w:tcBorders>/g) ?? []).length);
    session.destroy();
  }
  expect(1).toBe(1);
}, 60_000);
T
HEADC=$(git log --format=%H -1 --grep="style by position after row and column edits")
for r in 00d0e63faf ba9704f6fa $HEADC; do
  git checkout $r -- $SRC; echo "##### source $r"
  bun run build:docx-wasm > build.log 2>&1 || { tail -30 build.log; exit 1; }
  bun test --isolate packages/docx-react/src/zzProbe.test.ts 2>&1 | grep -E 'PROBE|^\(|error' 
done
bun test --isolate packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts 2>&1 | grep -iE 'style|^ *[0-9]+ (pass|fail)' | head
exit 0
