CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
bun run build:agents > /dev/null 2>&1
bun run typecheck:shared > /dev/null 2>&1; bun run --filter './packages/*' typecheck; echo "RESULT $? types"
bun test --isolate $(git ls-files 'packages/docx/src/yrs/*Save*.test.ts' packages/docx/src/yrs/fieldsWhenAlone.test.ts | sed 's#^#./#'); echo "RESULT $? bun"
