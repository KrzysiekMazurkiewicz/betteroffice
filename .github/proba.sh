cargo test --locked --no-fail-fast -p betteroffice-docx-parse; s=$?
echo "RESULT $s docx-parse"; exit $s
