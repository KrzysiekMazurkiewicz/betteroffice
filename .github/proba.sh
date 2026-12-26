#!/bin/bash
# packages/agents with every engine built, on this branch
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
bun run build:wasm > build.log 2>&1 || { tail -30 build.log; exit 1; }
bun run build:agents > agents.log 2>&1; echo "AGENTS BUILD $?"
bun test --isolate packages/agents/ > t.log 2>&1; echo "AGENTS TESTS $?"
grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error' t.log | sort | uniq -c | sort -rn | head -60
