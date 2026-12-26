#!/bin/bash
# New tests on the source from before the fix; failures are expected.
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
git checkout 0a022fa47d -- crates/docx-edit/src crates/docx-parse/src || exit 1
cargo test --locked -p betteroffice-docx-edit --test table_minimal_patch > rust.log 2>&1
echo "== rust, before the fix"; grep -E "^test result|FAILED$|^error" rust.log
bun run build:docx-wasm > wasm.log 2>&1; echo "== engine $?"; grep -E "^error" -A6 wasm.log | head -20
for t in tableCommandOutsideSave tableMergeSave tableBookmarksSave spliceDifferential; do
  bun test packages/docx/src/yrs/$t.test.ts > ts.log 2>&1
  echo "== $t, before the fix"; grep -E "^ *[0-9]+ (pass|fail)|^\(fail" ts.log | cut -c1-220
done
exit 0
