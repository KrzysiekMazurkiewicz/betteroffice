CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
bun test --isolate packages/docx/src/yrs/projection.depth.test.ts packages/docx/src/yrs/projection.parity.test.ts packages/docx/src/yrs/sectionSavePlan.parity.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip)|^error|Unhandled error'
exit ${PIPESTATUS[0]}
