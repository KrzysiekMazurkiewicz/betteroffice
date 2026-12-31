r=0
step() { "$@"; local s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
step cargo fmt --all --check
step bun scripts/check-changeset-length.ts
step cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test 'table*'
step cargo test --locked --no-fail-fast -p betteroffice-docx-layout
step cargo clippy --locked --all-targets -p betteroffice-docx-layout -p betteroffice-docx-edit -- -D warnings
exit $r
