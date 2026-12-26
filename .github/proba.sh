CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/tmp/b.log 2>&1 || tail -40 /tmp/b.log
(cd packages/docx && bun x tsc --noEmit && echo TSC ok); (cd packages/docx-react && bun x tsc --noEmit && echo TSC ok)
bun scripts/api-surface.ts --check docx >/dev/null 2>&1; echo API $?
git diff --exit-code --stat -- packages/docx/src/wasm/generated; echo GENERATED $?
bun test --isolate packages/docx/src/yrs/residentCommandTableFormulas.test.ts packages/docx-react/src/components/toolbar/tableFormulaMenu.test.tsx packages/docx/src/yrs/tableFormula.test.ts 2>&1 | grep -v '^$' | tail -60
B=$(git rev-parse 93bd52f3b0)
T=$(git diff --name-only --diff-filter=AM $B HEAD -- 'packages/**/*.test.ts' 'packages/**/*.test.tsx')
git diff --name-only --diff-filter=M $B HEAD -- crates packages ':!*.test.ts' ':!*.test.tsx' ':!*residentCommandTestSupport.ts' | xargs git checkout $B --
git diff --name-only --diff-filter=A $B HEAD -- crates packages ':!*.test.ts' ':!*.test.tsx' | xargs rm -f
echo "restored: $(git diff --stat HEAD | tail -1)"
echo "=== ON MAIN"
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/tmp/b.log 2>&1 || tail -20 /tmp/b.log
for t in $T; do echo "== $t"; bun test --isolate $t 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|error)|Cannot find' | cut -c1-160; done
true
