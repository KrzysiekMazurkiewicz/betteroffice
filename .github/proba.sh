#!/bin/bash
# Tests of this branch on three engines (main, the first commit, the head), then the plan time and the agents tests.
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
HEAD_C=6d7e073f4a; FIRST=647f828b6d; MAIN=00d0e63faf
T=packages/docx/src/yrs; G=packages/docx/src/wasm/generated
for c in $MAIN $FIRST $HEAD_C; do
  git checkout -q $c -- crates || exit 1
  bun run build:docx-wasm > build.log 2>&1 || { tail -30 build.log; exit 1; }
  mkdir "engine-$c" && cp -R $G/. "engine-$c/"
done
use() { cp -R "engine-$1/." $G/; }
for c in $MAIN $FIRST $HEAD_C; do
  use $c; echo "=== TESTS engine $c"
  bun test --isolate $T/fieldNeighbourSave.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)'
done
cat > $T/zzTime.test.ts <<'TS'
import { beforeAll, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { rezipPartsToArrayBuffer, toBytes } from '../docx/rezip/parts';
import { preloadEditWasm } from '../wasm/edit';
import { preloadOpcWasm } from '../wasm/opc';
import { createYrsSession } from './index';
beforeAll(async () => {
  await preloadEditWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/edit/docx_edit_bg.wasm'))));
  await preloadOpcWasm(new Uint8Array(readFileSync(resolve(import.meta.dir, '../wasm/generated/opc/ooxml_opc_bg.wasm'))));
}, 30_000);
const t = (v: string) => `<w:r><w:t xml:space="preserve">${v}</w:t></w:r>`;
const id = (i: number) => (0x0b000000 + i).toString(16).toUpperCase().padStart(8, '0');
test('time', async () => {
  for (const [n, edited] of [[1500, 1500], [3000, 3000], [6000, 6000], [6000, 1], [6000, 30]]) {
    const parts = new Map<string, Uint8Array>();
    parts.set('[Content_Types].xml', toBytes('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'));
    parts.set('_rels/.rels', toBytes('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="d" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'));
    parts.set('word/document.xml', toBytes(`<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"><w:body>${Array.from({ length: n }, (_, i) => `<w:p w14:paraId="${id(i)}">${t('letter ')}${t('aabb tail of the paragraph')}</w:p>`).join('')}<w:sectPr/></w:body></w:document>`));
    const s = await createYrsSession();
    s.openDocx(new Uint8Array(rezipPartsToArrayBuffer(parts)), true);
    for (let i = 0; i < edited; i++) s.insertText({ story: 'body', paraId: id(i), offset: 8 }, 'a');
    const start = performance.now();
    const plan = s.paragraphSavePlan() as any;
    const ms = performance.now() - start;
    const part = plan.splicedParts[0];
    console.log(`TIME paragraphs ${n} edited ${edited}: plan ${ms.toFixed(0)} ms, patches ${part.paragraphPatches.length}, legacy ${part.legacyParagraphs.length}`);
    s.destroy();
  }
}, 900_000);
TS
for k in 1 2 3; do for c in $MAIN $FIRST $HEAD_C; do
  use $c; echo "=== TIME engine $c round $k"
  bun test --isolate $T/zzTime.test.ts 2>&1 | grep -E 'TIME|error'
done; done
bun run build:agents > agents.log 2>&1; echo "AGENTS BUILD $?"
cd packages/agents; bun run typecheck; echo "AGENTS TYPES $?"
bun test --isolate test 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)'
true
