export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
git config user.name t; git config user.email t@example.com
git fetch -q https://github.com/openooxml/betteroffice.git pull/3557/head && git merge -q --no-edit FETCH_HEAD; echo "merge $?"
T=packages/docx/src/yrs/fieldDataSave.test.ts
bun run build:docx-wasm > /tmp/w.log 2>&1; echo "wasm $?"
echo "== 3557 test as it is"; bun test --isolate $T 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)'
sed -i 's/<!-- note -->/<!-- a--b -->/' $T; git diff --stat
echo "== with a--b"; bun test --isolate $T packages/docx/src/yrs/unusualXmlSave.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail)'
exit 0
