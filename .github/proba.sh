set -u
S0=packages/docx/src/yrs/zzField.test.ts
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
SRC="crates/docx-edit/src/seed.rs crates/docx-edit/src/ops/paragraph.rs crates/docx-edit/src/ops/resolve.rs packages/docx/src/yrs/yrsToDocument.ts"
b() { bun run build:docx-wasm > build.log 2>&1; echo "build $?"; grep -E '^(error|warning: unused)|error\[' -A9 build.log | head -80; }
r() { bun test --isolate $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts > t.log 2>&1; }
s() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' t.log | sed 's/ \[.*//' | sort -u; }
echo "=== FMT"; cargo fmt --all; git diff -- crates | head -150
sed -e "/^const CASES/,\$d" $Y/tabStopsInherited.test.ts > $S0
cat >> $S0 <<'T'
it('field and control', async () => {
  void [parseDocx, describe, expect, project, shown, written, textAfterTab, tab, first, BY];
  const text = '<w:r><w:rPr><w:b/><w:rPrChange w:id="8" w:author="Ann"><w:rPr/></w:rPrChange></w:rPr><w:t>text</w:t></w:r>';
  for (const [name, runs] of [['field', `<w:fldSimple w:instr=" AUTHOR ">${text}</w:fldSimple>`], ['control', `<w:sdt><w:sdtPr/><w:sdtContent>${text}</w:sdtContent></w:sdt>`]] as const) {
    const show = async (s: YrsSession) => new TextDecoder().decode(unzipContainer(await save(s))['word/document.xml']).match(/<w:p[ >].*?<\/w:p>/s)?.[0];
    const a = (await open(fixture('<w:pStyle w:val="Lead"/>', runs))).session;
    a.rejectChange({ revisionId: '8' });
    console.log('OUT reject', name, await show(a));
    const b = (await open(fixture('<w:pStyle w:val="Lead"/>', runs))).session;
    b.applyParagraphStyle(first(b), 'Entry');
    console.log('OUT restyle', name, await show(b));
  }
});
T
b; r; echo "=== FIX"; s; grep -E '^\(fail\)|^error|^[-+] |tabStopsInherited.test.ts:[0-9]' t.log | cut -c1-200 | head -170
(cd packages/docx && bun x tsc --noEmit | grep -E 'yrsToDocument|tabStops' | head)
git checkout a05e8213f2b4400d02cf57565fd1ff9500588ff9 -- $SRC; b; r; echo "=== BEFORE"; s
git restore --source=93bd52f3b0 -- crates packages/docx/src; git restore --source=HEAD -- $Y/tabStopsInherited.test.ts; b; r; echo "=== MAIN"; s
bun test $S0 2>&1 | grep -E 'OUT|rror' | cut -c1-900
