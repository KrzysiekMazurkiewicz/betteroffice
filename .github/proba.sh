export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0
f=0
run() { "$@"; local s=$?; echo "RESULT $s $*"; [ $s = 0 ] || f=1; }
run cargo fmt --all --check
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
run git diff --exit-code -- packages/docx/src/wasm/generated
bun run typecheck:shared > /dev/null 2>&1; bun run build:agents > /dev/null 2>&1
run bun run --filter './packages/*' typecheck
run bun scripts/api-surface.ts --check docx
run bun test --isolate ./packages/docx-react/src/components/DocxEditor/localizedNormalName.test.tsx ./packages/docx/src/yrs/{renderPng,changeInsideFieldSave,partsByTheirLinkSave}.test.ts ./packages/agents/test/{localized-normal,docx-part-names}.test.ts
run cargo clippy --locked -p betteroffice-docx-parse -p betteroffice-docx-edit -p betteroffice-docx --all-targets -- -D warnings
for p in betteroffice-docx-edit betteroffice-docx-parse betteroffice-docx; do cargo test --locked --no-fail-fast -p $p; s=$?; echo "RESULT $s $p"; [ $s = 0 ] || f=1; done
exit $f
