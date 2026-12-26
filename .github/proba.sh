D=packages/docx-react/src/components/dialogs/TablePropertiesDialog
f() { grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)$|^error|error TS|Expected|Received|Unable'; }
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > w.log 2>&1; echo "wasm $?"
echo "== with the fix"; bun test --isolate $D.test.tsx 2>&1 | f
bun test --isolate packages/docx-i18n shared/i18n-glossary scripts/hardcoded-ui-strings.test.ts 2>&1 | f
(cd packages/docx-react && bun x tsc --noEmit | head -20); echo tsc done
echo "== without the fix"; git checkout -q 6903cfdd76 -- $D.tsx; bun test --isolate $D.test.tsx 2>&1 | f
