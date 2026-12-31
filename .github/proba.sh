set -x
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > w.log 2>&1 || { tail -40 w.log; exit 1; }
F="packages/docx/src/yrs/residentCommandTables.test.ts packages/docx/src/yrs/residentTableUnavailable.worker.test.ts packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts packages/docx-react/src/components/DocxEditor/peerless/toolbarUnsupported.test.ts"
R=0
bun test --isolate $F || R=1
bun scripts/check-engine-surface.ts docx || R=1
bun run --filter '@betteroffice/fonts-latin' --filter '@betteroffice/fonts-intl' --filter '@betteroffice/fonts-cjk' build > f.log 2>&1 || tail -20 f.log
(cd packages/fonts && bunx tsup) > g.log 2>&1 || tail -20 g.log
bunx napi build --cwd bindings/docx-native --platform --release -- --locked > n.log 2>&1 || { tail -40 n.log; R=1; }
git diff --exit-code bindings/docx-native/index.d.ts || R=1
bun run --cwd bindings/docx-native --if-present build:js > j.log 2>&1 || tail -20 j.log
bun test bindings/engine-parity/docx.test.ts || R=1
bun test --isolate --preload ./scripts/native-engine-preload.ts packages/docx/src/yrs/residentCommandTables.test.ts || R=1
echo "=== WITHOUT THE EXPLICIT OFF VALUE (failures expected) ==="
sed -i 's/if inherited \&\& own_no_wrap(tc_pr) != Some(false)/if inherited \&\& own_no_wrap(tc_pr) == None \&\& false/' crates/docx-edit/src/ops/table.rs
git diff --stat crates
bun run build:docx-wasm > w2.log 2>&1 || { tail -40 w2.log; R=1; }
bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts && R=1
echo "=== RESULT $R ==="
exit $R
