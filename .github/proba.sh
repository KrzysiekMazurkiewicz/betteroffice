#!/bin/bash
cargo fmt --all --check; echo "== fmt $?"
cargo clippy --locked -p betteroffice-docx-edit --test table_minimal_patch -- -D warnings > c.log 2>&1; echo "== clippy $?"
cargo test --locked -p betteroffice-docx-edit --test table_minimal_patch > rust.log 2>&1
echo "== rust"; grep -E "^test result|FAILED$|^error|panicked" -A2 rust.log | cut -c1-1500
exit 0
