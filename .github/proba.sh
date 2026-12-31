r=0
step() { "$@"; local s=$?; echo "RESULT $s $*"; [ $s = 0 ] || r=1; }
M=cca9d0c2b474c739c33159729ce9c3b13ffefb13; F="crates/docx-edit/src/engine.rs crates/docx-layout/src/measure_blocks.rs"
git checkout -q $M -- $F || exit 1
cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test table_autofit_contents turned; echo "WITHOUT FIXES $? (101 expected)"
git checkout -q HEAD -- $F; touch $F
step git diff --exit-code HEAD
step cargo test --locked --no-fail-fast -p betteroffice-docx-edit --test 'table*'
step cargo test --locked --no-fail-fast -p betteroffice-docx-layout
step cargo fmt --all --check
step bun scripts/check-changeset-length.ts
step cargo clippy --locked --all-targets -p betteroffice-docx-layout -p betteroffice-docx-edit -- -D warnings
exit $r
