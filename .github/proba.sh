export CARGO_TERM_COLOR=never
cargo fmt --all --check | head -20
cargo test --locked -p betteroffice-docx-edit --test table_styles 2>&1 | tail -60 | cut -c1-3000
exit 0
