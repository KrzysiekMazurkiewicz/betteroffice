r=0; step() { "$@"; s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off NODE_OPTIONS=--max-old-space-size=8192
step bun run build:docx-wasm --parity
step bun test --isolate packages/docx/src/yrs/projection.depth.test.ts packages/docx/src/yrs/projection.parity.test.ts packages/docx/src/yrs/sectionSavePlan.parity.test.ts
for p in docx xlsx pptx; do
  ( cd bindings/$p-native && bun run build:debug && bun run build:js ); s=$?; echo "RESULT $s native $p"; [ $s = 0 ] || r=1
done
step bun test bindings/engine-parity/docx.test.ts
step bun test bindings/docx-native/parity.test.ts bindings/docx-native/engine.test.ts
step bun test --isolate --preload ./scripts/native-engine-preload.ts packages/agents/
exit $r
