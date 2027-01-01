f=0
run() { echo "::group::$1"; shift; "$@"; local s=$?; echo "::endgroup::"; echo "RESULT $s $*"; [ $s = 0 ] || f=1; }
run fmt cargo fmt --all --check
run clippy cargo clippy --locked -p betteroffice-docx-parse -p betteroffice-docx-edit --all-targets -- -D warnings
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
run yrs bun test --isolate packages/docx/src/yrs packages/docx/src/docx
run parse cargo test --locked --no-fail-fast -p betteroffice-docx-parse
run edit cargo test --locked --no-fail-fast -p betteroffice-docx-edit
exit $f
