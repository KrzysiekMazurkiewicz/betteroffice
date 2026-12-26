export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > wasm.log 2>&1; echo "wasm $?"
Y=packages/docx/src/yrs; P=packages/docx-react/src/components/DocxEditor
T="$Y/clipboardFragment.test.ts $Y/viewerSelection.test.ts $Y/tableClipboard.test.ts $Y/clipboardWorker.test.ts $P/yrsCommands.clipboard.test.ts $P/YrsInput.clipboard.test.tsx $P/peerless/clipboard.test.ts"
echo "== WITH FIX"; bun test --isolate $T > a.log 2>&1; grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)|^error|Expected|Received' a.log | cut -c1-300
echo "== TSC"; (cd packages/docx && bun x tsc --noEmit | tail -5); (cd packages/docx-react && bun x tsc --noEmit | tail -5)
echo "== API"; bun scripts/api-surface.ts --check docx 2>&1 | tail -20
echo "== WITHOUT FIX"
for f in $Y/clipboardFragment.ts $Y/storyPlainText.ts $Y/viewerSelection.ts $P/yrsCommands.ts; do git checkout a8c5ea7856 -- $f || echo "checkout failed $f"; done
bun test --isolate $T > b.log 2>&1; grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)|Expected|Received' b.log | cut -c1-300
