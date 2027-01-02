export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
for w in docx xlsx pptx; do bun run build:$w-wasm > build-$w.log 2>&1; echo "RESULT $? build $w"; done
bun run typecheck:shared > /dev/null 2>&1; bun run build:agents > /dev/null 2>&1
bun test --isolate ./packages/agents/test/; echo "RESULT $? agents"
