set -x
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off NODE_OPTIONS=--max-old-space-size=8192
bun run build:docx-wasm > w.log 2>&1 || { tail -40 w.log; exit 1; }
R=0
bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/residentTableUnavailable.worker.test.ts packages/docx-react/src/components/dialogs packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-react/src/components/DocxEditor/peerless/toolbarUnsupported.test.ts packages/docx-react/src/commands || R=1
bun scripts/check-engine-surface.ts docx || R=1
bunx napi build --cwd bindings/docx-native --platform --release -- --locked > n.log 2>&1 || { tail -40 n.log; R=1; }
git diff --exit-code bindings/docx-native/index.d.ts || R=1
bun run --cwd bindings/docx-native --if-present build:js > j.log 2>&1 || { tail -30 j.log; R=1; }
bun test bindings/engine-parity/docx.test.ts bindings/raw-surface.test.ts || R=1
bun test --isolate --preload ./scripts/native-engine-preload.ts packages/docx/src/yrs/residentCommandTables.test.ts || R=1
echo "=== RESULT $R ==="
exit $R
