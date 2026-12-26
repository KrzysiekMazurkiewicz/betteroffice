export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
OLD=f34f3d7e0868cd2608a251dbb2b56f57540818ca; Y=packages/docx/src/yrs
TESTS="$Y/tableSort.test.ts $Y/residentCommandTables.test.ts"
short() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error|^Expected|^Received|^Ran|SyntaxError' | sort -u; }
build() { bun run build:docx-wasm > build.log 2>&1; echo "build $1 $?"; grep -E '^error' -A8 build.log | head -40; }
bun scripts/api-surface.ts --check docx > api.log 2>&1; echo "api $?"; tail -2 api.log
bun scripts/check-changeset-length.ts > c.log 2>&1; echo "changeset $?"
build new
echo "== with the fix"; bun test --isolate $TESTS 2>&1 | short
echo "== without the fix"
git checkout $OLD -- $(git diff --name-only --diff-filter=M $OLD HEAD | grep -v '^\.github' | grep -vE '\.test\.|residentCommandTestSupport')
build old
bun test --isolate $TESTS 2>&1 | short | cut -c1-200
