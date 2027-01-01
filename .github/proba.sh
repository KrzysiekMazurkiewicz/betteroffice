export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0
f=0
run() { echo "::group::$1"; shift; "$@"; local s=$?; echo "::endgroup::"; echo "RESULT $s $*"; [ $s = 0 ] || f=1; }
run fmt cargo fmt --all --check
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
run generated git diff --exit-code -- packages/docx/src/wasm/generated
run shared bun run typecheck:shared
run agents bun run build:agents
run types bun run --filter './packages/*' typecheck
run api bun scripts/api-surface.ts --check docx
run clippy cargo clippy --locked -p betteroffice-docx-parse -p betteroffice-docx-edit -p betteroffice-docx --all-targets -- -D warnings
run bun bun test --isolate packages/docx/src/yrs packages/docx/src/docx packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/toolbar packages/docx-react/src/commands
for p in betteroffice-docx-parse betteroffice-docx betteroffice-docx-edit; do cargo test --locked --no-fail-fast -p $p; s=$?; echo "RESULT $s $p"; [ $s = 0 ] || f=1; done
exit $f
