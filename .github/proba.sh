export NODE_OPTIONS=--max-old-space-size=8192 CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > w.log 2>&1 || { tail -40 w.log; exit 1; }
r=0
run() { "$@"; s=$?; echo "RESULT $s $*" | cut -c1-200; [ $s = 0 ] || r=1; }
run git diff --exit-code -- packages/docx/src/wasm/generated
run bun scripts/check-changeset-length.ts
run bun run typecheck:shared
run bun run build:agents
run bun run --filter './packages/*' typecheck
run bun scripts/api-surface.ts --check docx
run bun test --isolate $(ls packages/docx/src/yrs/*.test.ts | grep -iE '/[^/]*(table|command|cell)[^/]*$')
run bun test --isolate packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/commands
run bun test --isolate packages/docx-react/src/components/dialogs packages/docx-react/src/components/ui packages/docx-react/src/components/toolbar
bunx napi build --cwd bindings/docx-native --platform --release -- --locked > n.log 2>&1 || { tail -40 n.log; r=1; }
run git diff --exit-code bindings/docx-native/index.d.ts
bun run --cwd bindings/docx-native --if-present build:js > j.log 2>&1 || { tail -30 j.log; r=1; }
run bun test bindings/engine-parity/docx.test.ts
run cargo fmt --all --check
run cargo fmt --all --check --manifest-path bindings/Cargo.toml
run cargo clippy --locked -p betteroffice-docx-edit --all-targets -- -D warnings
run cargo test --locked -p betteroffice-docx-edit
exit $r
