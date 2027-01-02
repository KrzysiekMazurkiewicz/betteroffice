export CARGO_TERM_COLOR=never NODE_OPTIONS=--max-old-space-size=8192 NO_COLOR=1
git() { command git "$@"; }
bun run build:docx-wasm > /tmp/w.txt 2>&1; grep -E "^error|Error" -A12 /tmp/w.txt | head -40
echo "== sizes"; bun test scripts/wasm-size-budget.test.ts scripts/wasm-artifact-size.test.ts scripts/wasm-memory.test.ts 2>&1 | grep -E "^\(fail\)|docx|Received|Expected| (pass|fail)$" | head -40; ls -l packages/docx/src/wasm/generated/*/*.wasm
echo "== generated"; git diff --stat -- packages/docx/src/wasm/generated
echo "== native"; (cd bindings/docx-native && bunx napi build --platform --release > /tmp/n.txt 2>&1 || tail -20 /tmp/n.txt; (cd js && bunx tsup > /tmp/n2.txt 2>&1 || tail -8 /tmp/n2.txt)); git diff --stat -- bindings
bun scripts/check-engine-surface.ts docx 2>&1 | tail -5
bun test bindings/raw-surface.test.ts 2>&1 | grep -E "^\(fail\)| (pass|fail)$"
for p in docx agents cli; do (cd packages/$p && bunx tsup > /tmp/t.txt 2>&1 || tail -5 /tmp/t.txt); done
echo "== agents"; bun test --isolate --preload ./scripts/native-engine-preload.ts packages/agents/ > /tmp/a 2>&1; grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)$" /tmp/a | sort | uniq -c | head -40; grep -B16 "^(fail)" /tmp/a | head -70 | cut -c1-260
exit 0
