WRITE_SAVE_MESSAGE=1 cargo test --locked -p betteroffice-docx-parse --lib the_page_has_the_schema 2>&1 | tail -5
git diff --stat; echo APIPATCH; git diff -- packages/docx/src/docx/saveMessage.json crates/docx-parse/src/serializer/save_message | xz -9 | base64 -w 4000
echo "== end"
exit 0
