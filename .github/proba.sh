r=0; step() { "$@"; s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
step cargo test --locked --no-fail-fast -p betteroffice-docx --all-features
( cd bindings/docx-native && bun x napi build --platform ); echo "RESULT $? native build"
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity; echo "RESULT $? wasm"
step bun test bindings/engine-parity/docx.test.ts
step bun scripts/check-engine-surface.ts docx
step bun run build:agents
step bun test --isolate packages/agents
exit $r
