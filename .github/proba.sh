export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
bun run build:docx-wasm --parity > /tmp/w.txt 2>&1; grep -E "^error|Error" -A12 /tmp/w.txt | head -40
bun test --isolate $(ls packages/docx/src/yrs/*navailable*.test.ts packages/docx/src/yrs/tableStyles.test.ts) > /tmp/o 2>&1; grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)$" /tmp/o | sort | uniq -c; grep -B14 "^(fail)" /tmp/o | head -60 | cut -c1-300
grep -n "build" bindings/docx-native/package.json
(cd bindings/docx-native && bun run build > /tmp/n.txt 2>&1 || tail -20 /tmp/n.txt)
bun test --isolate $(ls packages/agents/test/docx*.test.ts) > /tmp/a 2>&1; grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)$" /tmp/a | sort | uniq -c | head -40; grep -B14 "^(fail)" /tmp/a | head -60 | cut -c1-300
exit 0
