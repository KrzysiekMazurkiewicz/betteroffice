export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
bun run build:docx-wasm --parity > /tmp/w.txt 2>&1; grep -E "^error|Error" -A12 /tmp/w.txt | head -40
(cd bindings/docx-native && bun run build > /tmp/n.txt 2>&1 || tail -20 /tmp/n.txt)
bun test --isolate packages/agents scripts > /tmp/a 2>&1; grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)$" /tmp/a | sort | uniq -c | head -60; grep -B14 "^(fail)" /tmp/a | head -80 | cut -c1-300
exit 0
