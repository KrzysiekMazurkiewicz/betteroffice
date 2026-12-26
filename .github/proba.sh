export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:wasm > /tmp/build.log 2>&1; echo "BUILD $?"; tail -5 /tmp/build.log | cut -c1-200
bun run build:agents > /tmp/agents.log 2>&1; echo "agents build $?"
bun test --isolate packages/agents/test/docx-merge-cells.test.ts 2>&1 | grep -E "^ *[0-9]+ (pass|fail|todo)|\((pass|fail|todo)\)|^error"
