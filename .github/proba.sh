export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never NODE_OPTIONS=--max-old-space-size=8192
set -x
bun scripts/check-engine-surface.ts docx; echo "RESULT surface $?"
bun run build:docx-wasm > w.log 2>&1 || tail -40 w.log
git status --short
bun test packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/residentTableUnavailable.worker.test.ts packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-react/src/components/DocxEditor/peerless/tableSortDialog.test.tsx 2>&1 | grep -vE "^\(pass\)" | tail -60
(cd bindings/docx-native && bunx napi build --platform --release -- --locked && bun run --if-present build:js) > n.log 2>&1 || tail -30 n.log
git diff --exit-code -- 'bindings/*-native/index.d.ts'; echo "RESULT declarations $?"
bun test bindings/engine-parity/docx.test.ts bindings/docx-native/index.test.ts 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)"; echo "RESULT native done"
