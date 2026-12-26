export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
F='^\((pass|fail)\)|^ *[0-9]+ (pass|fail|skip)$'
PNG="packages/docx/src/yrs/renderPng.test.ts"
AG="test/localized-normal.test.ts"
OLD=f86d20d23c42fee40cbfa09cf80448badbe57aa7
echo "== START"
bun run build:docx-wasm > wasm.log 2>&1; echo "RESULT $? docx wasm"
for p in xlsx pptx; do bun run build:$p-wasm > $p.log 2>&1; echo "RESULT $? $p wasm"; done
png() { bun test $PNG > g.log 2>&1; grep -E "$F" g.log | grep -E "fail|localized| pass$| skip$" | cut -c1-200; grep -E "^[-+] |^Expected|^Received|rror:" g.log | grep -v "::error" | cut -c1-200 | uniq | head -30; }
ag() { (cd packages/agents && bun test $AG) > a.log 2>&1; grep -E "$F" a.log | cut -c1-200; grep -E "^[-+] |^Expected|^Received|rror:" a.log | grep -v "::error" | cut -c1-200 | uniq | head -30; }
echo "== green png"; png
echo "== green agents"; ag
echo "== red png"; git checkout -q $OLD -- packages/docx/src/yrs/renderPng.ts; png
echo "== red agents: png exporter only"; ag
git checkout -q HEAD -- packages/docx
echo "== red agents: render.ts"; git checkout -q $OLD -- packages/agents/src/render.ts; ag; git checkout -q HEAD -- packages/agents
echo "== red agents: document.ts"; git checkout -q $OLD -- packages/agents/src/document.ts; ag; git checkout -q HEAD -- packages/agents
git status --short | head
echo "== all agents"; (cd packages/agents && bun test) > all.log 2>&1; echo "RESULT $? agents"; grep -E "^\(fail\)|^ *[0-9]+ (pass|fail|skip)$" all.log | sort | uniq | cut -c1-200 | head -40
echo "== END"
