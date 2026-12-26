unset CARGO_PROFILE_RELEASE_CODEGEN_UNITS
cargo fmt --all; git diff | base64 -w0 | sed 's/^/FMT /'; echo
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
r() { "$@" > /tmp/o.log 2>&1; echo "RC $? $*"; grep -aE "^test .*FAILED|^NATIVE|^test result: .* [1-9][0-9]* failed|^error|^warning: unused|panicked|^  *(left|right):|^  *-->" /tmp/o.log | cut -c1-700 | head -60; grep -a "^test result" /tmp/o.log | awk '{p+=$4;f+=$6} END{print "SUM",p,f}'; }
r cargo test --locked -p betteroffice-docx-edit --test table_minimal_patch -- --nocapture
r cargo test --locked -p betteroffice-docx-parse --lib
r cargo test --locked -p betteroffice-docx-edit --lib
bun run build:docx-wasm > /tmp/b.log 2>&1 || { echo BUILD FAILED; tail -20 /tmp/b.log; }
bun test --isolate packages/docx/src/yrs/tableRowSpans packages/agents/test/docx-merge-cells packages/docx/src/yrs/table 2>&1 | grep -aE "^\(fail|^ *[0-9]+ (pass|fail)|error:|Received|Expected" | cut -c1-900 | head -80
cat > /tmp/v.ts <<'EOX'
import { expect, test } from 'bun:test';
import { rezipContainer, unzipContainer } from '../wasm/opc';
import { toBytes } from '../docx/rezip/parts';
import type { YrsSession } from './index';
import { SAVE_PATHS, W, W14, documentXml, setupStructuralPackageSaves, structuralFixture } from './structuralSaveTestSupport';
const save = setupStructuralPackageSaves();
const root = `<w:document xmlns:w="${W}" xmlns:w14="${W14}">`;
let n = 0;
const p = (t = '', pr = '') => `<w:p w14:paraId="${(++n).toString(16).toUpperCase().padStart(8, '0')}">${pr}${t && `<w:r><w:t>${t}</w:t></w:r>`}</w:p>`;
const c = (content: string, pr = '') => `<w:tc><w:tcPr><w:tcW w:w="2400" w:type="dxa"/>${pr}</w:tcPr>${content}</w:tc>`;
const own = '<w:tcMar><w:left w:w="210" w:type="dxa"/></w:tcMar><w:vAlign w:val="bottom"/>';
const FIELD = `<w:p w14:paraId="0A000001"><w:r><w:fldChar w:fldCharType="begin"><w:fldData xml:space="preserve">AAAA</w:fldData></w:fldChar></w:r><w:r><w:instrText xml:space="preserve"> ADDIN X </w:instrText></w:r><w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>field</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r></w:p>`;
const body = FIELD + '<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr><w:tblGrid><w:gridCol w:w="2400"/><w:gridCol w:w="2400"/></w:tblGrid>' +
  `<w:tr>${c(p('merged'), '<w:gridSpan w:val="2"/><w:vMerge w:val="restart"/>')}</w:tr>` +
  `<w:tr>${c(p('', '<w:pPr><w:pStyle w:val="Heading2"/><w:jc w:val="right"/></w:pPr>'), '<w:gridSpan w:val="2"/><w:vMerge/>' + own)}</w:tr>` +
  `<w:tr>${c(p('left'))}${c(p('right'))}</w:tr></w:tbl>` + p('after');
const at = (row: number, column = 0) => ({ story: 'body', tableIndex: 0, row, column });
const parts = () => { const x = unzipContainer(structuralFixture(root)); x['word/document.xml'] = toBytes(`${root}<w:body>${body}</w:body></w:document>`); return rezipContainer(x); };
const table = (xml: string) => xml.slice(xml.indexOf('<w:tbl>'), xml.indexOf('</w:tbl>'));
for (const path of SAVE_PATHS) for (const [name, edit, keeps] of [
  ['deleteRow 1', (s: YrsSession) => void s.deleteRow({ anchor: at(1), head: at(1) }), ['merged', 'left', 'fldData']],
  ['insertColumn', (s: YrsSession) => void s.insertColumn(at(2, 1), 'right'), ['w:w="210"', 'w:val="bottom"', 'Heading2', '<w:jc w:val="right"/>', 'merged']],
  ['splitCell', (s: YrsSession) => void s.splitCell(at(0), 2, 2), ['w:w="210"', 'w:val="bottom"', 'Heading2', '<w:jc w:val="right"/>', 'merged']],
] as const) test(`${path}: ${name}`, async () => {
  const xml = documentXml(await save(path, parts(), (e) => edit(e as unknown as YrsSession)));
  console.log(`XML ${path.slice(0, 6)} ${name}: lost=[${keeps.filter((k) => !xml.includes(k))}] ${table(xml).replace(/ w:type="dxa"| w14:paraId="\w+"/g, '').slice(140)}`);
  for (const k of keeps) expect(xml).toContain(k);
});
EOX
git fetch -q https://github.com/openooxml/betteroffice 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa
git switch -q -f --detach 93bd52f3b01ec65b53c4a8af0cb2851b925aadfa || echo SWITCH FAILED
bun install --frozen-lockfile > /tmp/i.log 2>&1 || tail -5 /tmp/i.log
cp /tmp/v.ts packages/docx/src/yrs/verdict.test.ts
bun run build:docx-wasm > /tmp/b.log 2>&1 || { echo BUILD FAILED; tail -20 /tmp/b.log; }
echo "== MAIN"; bun test --isolate ./packages/docx/src/yrs/verdict.test.ts 2>&1 | grep -aE '^XML|^\((pass|fail)|^ *[0-9]+ (pass|fail)|error:' | cut -c1-300
