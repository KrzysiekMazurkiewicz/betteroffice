export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
OLD=f34f3d7e0868cd2608a251dbb2b56f57540818ca; Y=packages/docx/src/yrs; G=packages/docx/src/wasm/generated/edit
TESTS="$Y/tableSort.test.ts $Y/residentCommandTables.test.ts"
short() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error|^[-+] |^Ran|SyntaxError'; }
build() { bun run build:docx-wasm > build.log 2>&1; echo "build $1 $?"; grep -E '^error' -A8 build.log | head -40; }
cargo fmt --all --check; echo "fmt $?"
bun scripts/check-changeset-length.ts | tail -3
build new
echo "== generated"; git diff -- $G/docx_edit.d.ts $G/docx_edit_bg.wasm.d.ts | grep '^[-+]'
echo "== with the fix"; bun test --isolate $TESTS $Y/residentCommandEditState.test.ts 2>&1 | short | head -80
(cd packages/docx && bun x tsc --noEmit | head -20); (cd packages/docx-react && bun x tsc --noEmit | head -20)
cargo test --locked -p betteroffice-docx-parse --lib row_ranges 2>&1 | grep -E '^test |^error|test result' -A4 | head -40
echo "== api"; cp -r packages/docx/api /tmp/api.orig; bun scripts/api-surface.ts --write docx 2>&1 | tail -3; diff -ru /tmp/api.orig packages/docx/api; echo "== api end"
echo "== without the fix"
git checkout -q -- packages/docx/api $G 2>/dev/null
git checkout $OLD -- $(git diff --name-only --diff-filter=M $OLD HEAD | grep -v '^\.github' | grep -vE '\.test\.|residentCommandTestSupport')
build old
bun test --isolate $TESTS 2>&1 | short | head -120
