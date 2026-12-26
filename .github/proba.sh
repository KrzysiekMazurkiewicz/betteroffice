set -u
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
f() { grep -vE '^ +(Compiling|Downloaded|Downloading)|^test .* ok$|^$|^running|stack backtrace|^ +[0-9]+:|^ +at ' | cut -c1-1500; }
cargo fmt --all --check > /dev/null; echo "RESULT fmt $?"
echo "RESULT == parse"; cargo test --locked -p betteroffice-docx-parse --lib 2>&1 | f | tail -60
echo "RESULT == edit"; cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test session_save --test paragraph_identities --test paragraph_patch_plan --test table_minimal_patch 2>&1 | f | tail -120
echo "RESULT == facade"; cargo test --locked --no-fail-fast -p betteroffice-docx 2>&1 | f | grep -v '^test result: ok' | tail -80
echo "RESULT == clippy"; cargo clippy --locked --all-targets -p betteroffice-docx -p betteroffice-docx-parse -p betteroffice-docx-edit -- -D warnings 2>&1 | grep -E -A12 '^(error|warning)' | head -60
echo "RESULT == ts"; bun run build:docx-wasm > /tmp/b 2>&1 || tail -30 /tmp/b
(cd packages/docx && bun test src/yrs/unusualXmlSave.test.ts 2>&1 | grep -vE '^ +at |^$' | cut -c1-1200 | tail -90)
