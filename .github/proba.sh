export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > wasm.log 2>&1; echo "wasm $?"
Y=packages/docx/src/yrs; P=packages/docx-react/src/components
T="$Y/residentCommandTableSelection.test.ts $P/DocxEditor/peerless/tableSelect.test.ts $P/DocxEditor/peerless/PeerlessPagedEditor.integration.test.tsx $P/toolbar/ToolbarOverflow.test.tsx"
echo "== WITH FIX"; bun test --isolate $T > a.log 2>&1; grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)|^error|Expected|Received' a.log | cut -c1-300
echo "== TSC"; (cd packages/docx && bun x tsc --noEmit | tail -5); (cd packages/docx-react && bun x tsc --noEmit | tail -5)
echo "== API"; bun scripts/api-surface.ts --check docx 2>&1 | tail -20
echo "== I18N"; bun test scripts/hardcoded-ui-strings.test.ts packages/docx-i18n shared/i18n-glossary 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)'; bun scripts/check-changeset-length.ts 2>&1 | tail -2
echo "== WITHOUT FIX"
git checkout db9bbf0605 -- $(git diff --name-only db9bbf0605 HEAD -- packages | grep -v '\.test\.')
bun test --isolate $T > b.log 2>&1; grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)' b.log | sort -u
