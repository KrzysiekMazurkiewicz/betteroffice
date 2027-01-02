export CARGO_TERM_COLOR=never NODE_OPTIONS=--max-old-space-size=8192 NO_COLOR=1 CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:docx-wasm > /tmp/w.txt 2>&1 || tail -20 /tmp/w.txt
bun run build:xlsx-wasm > /tmp/w2.txt 2>&1 || tail -20 /tmp/w2.txt
for p in xlsx pptx docx; do echo "== native $p"; (cd bindings/$p-native && bunx napi build --platform --release > /tmp/n.txt 2>&1 || tail -20 /tmp/n.txt; cd js && bunx tsup > /tmp/n2.txt 2>&1 || tail -8 /tmp/n2.txt); ls bindings/$p-native/*.node bindings/$p-native/index.js; done
echo "== raw"; bun test bindings/raw-surface.test.ts 2>&1 | grep -E "^\(fail\)| (pass|fail)$|rror:"
echo "== agents"; bun test --isolate --preload ./scripts/native-engine-preload.ts packages/agents/ > /tmp/a 2>&1; grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)$" /tmp/a | sort | uniq -c | head -40; grep "navailable" /tmp/a | head; grep -B16 "^(fail)" /tmp/a | head -70 | cut -c1-260
exit 0
