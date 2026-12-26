set -u
f() { grep -E '^test .*FAILED|^test result|panicked|^error|RESULT' | cut -c1-400; }
t() { cargo test --locked -p betteroffice-docx-edit --test session_save --test paragraph_identities --no-fail-fast 2>&1 | f; cargo test --locked -p betteroffice-docx --test edit_batches 2>&1 | f; }
cargo fmt --all --check > /dev/null; echo "RESULT fmt $?"
echo "RESULT == new"; t
cargo clippy --locked --all-targets -p betteroffice-docx-edit -- -D warnings 2>&1 | tail -2
git cat-file -e 026a82298f 2>/dev/null || git fetch -q --unshallow || git fetch -q origin; echo "RESULT == without the fix, new tests"
for c in docx-edit docx-parse betteroffice-docx; do git checkout -q 026a82298f -- crates/$c/src || echo "RESULT checkout failed"; done
git status --short | head -20
t
