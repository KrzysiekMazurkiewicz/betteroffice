export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
r=0; s() { local n=$1; shift; "$@" > /tmp/$n.log 2>&1; local c=$?; echo "RESULT $c $n"; [ $c = 0 ] || { r=1; grep -aE '^\(fail\)|^error|panicked|FAILED|Expected|Received|assert|not ' /tmp/$n.log | head -40; tail -25 /tmp/$n.log; }; }
s rust-equal cargo test --locked -p betteroffice-docx-edit --test table_equal_rows
s rust-table cargo test --locked -p betteroffice-docx-edit --lib ops::table
s rust-layout cargo test --locked -p betteroffice-docx-layout --lib equal_rows
s wasm bun run build:docx-wasm
s dts git diff --exit-code -- packages/docx/src/wasm/generated
s tables bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/tableMergeSave.test.ts packages/docx/src/yrs/residentTableUnavailable.worker.test.ts packages/docx/src/yrs/residentCommandWorker.test.ts
s react bun test --isolate packages/docx-react/src/commands packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/dialogs packages/docx-react/src/components/toolbar
s native bash -c "cd bindings/docx-native && bunx napi build --platform --release"
s surface bun scripts/check-engine-surface.ts docx
s parity bun test bindings/engine-parity/docx.test.ts
s native-engine bun test bindings/docx-native/engine.test.ts
s raw bun test bindings/raw-surface.test.ts
s native-tables bun test --isolate --preload ./scripts/native-engine-preload.ts packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/tableMergeSave.test.ts
exit $r
