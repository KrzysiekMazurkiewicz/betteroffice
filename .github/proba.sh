set -u
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
Y=packages/docx/src/yrs
SRC="crates/docx-edit/src/seed.rs crates/docx-edit/src/ops/paragraph.rs crates/docx-edit/src/ops/resolve.rs packages/docx/src/yrs/yrsToDocument.ts"
t() { echo "=== $1"; shift; bun test --isolate "$@" 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)|^error|^[-+] ' | cut -c1-300 | head -${H:-90}; }
b() { bun run build:docx-wasm > build.log 2>&1; echo "build $?"; grep -E '^(error|warning)' -A9 build.log | head -60; }
echo "=== FMT"; cargo fmt --all; git diff -- crates | head -200
cat > $Y/zzOrdinary.test.ts <<'T'
import { it } from 'bun:test';
T
sed -e "/^const CASES/,\$d" $Y/tabStopsInherited.test.ts > $Y/zzOrdinary.test.ts
cat >> $Y/zzOrdinary.test.ts <<'T'
it('ordinary restyle', async () => {
  for (const by of [undefined, BY]) {
    const { session } = await open(fixture('<w:pStyle w:val="Lead"/>', '<w:r><w:rPr><w:b/></w:rPr><w:t>one</w:t></w:r><w:r><w:t>two</w:t></w:r>'));
    session.applyParagraphStyle(first(session), 'Entry', by);
    const x = new TextDecoder().decode(unzipContainer(await save(session))['word/document.xml']);
    console.log('ORDINARY', by ? 'suggested' : 'direct', x.match(/<w:p>.*?<\/w:p>|<w:p .*?<\/w:p>/s)?.[0]);
    if (by) { session.rejectChange(all(session));
      const y = new TextDecoder().decode(unzipContainer(await save(session))['word/document.xml']);
      console.log('ORDINARY rejected', y.match(/<w:p>.*?<\/w:p>|<w:p .*?<\/w:p>/s)?.[0]); }
  }
  void [parseDocx, describe, expect, project, shown, written, textAfterTab, tab];
});
T
b; H=200 t FIX $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts
echo '=== ORD'; bun test $Y/zzOrdinary.test.ts 2>&1 | grep -E 'ORDINARY|rror|pass|fail'
echo '=== RUST'; cargo test -p docx-edit 2>&1 | grep -E '^test .*FAILED|^test result|panicked|^error' -A3 | head -80
git checkout 86ba82382e831fe2fae7d98e919cdc61d1492316 -- $SRC; b
echo "=== WITHOUT"; bun test --isolate $Y/tabStopsSave.test.ts $Y/tabStopsInherited.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' | sort -u

echo '=== ORD MAIN'; git checkout 86ba82382e831fe2fae7d98e919cdc61d1492316 -- crates packages/docx/src/yrs/yrsToDocument.ts; b; bun test $Y/zzOrdinary.test.ts 2>&1 | grep -E 'ORDINARY|rror|pass|fail'
