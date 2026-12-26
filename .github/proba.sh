export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
F='^\((pass|fail)\)|^ *[0-9]+ (pass|fail|skip)$'
T=packages/docx-react/src/components/DocxEditor/localizedNormalName.test.tsx
echo "== START"
bun run build:docx-wasm > wasm.log 2>&1; echo "RESULT $? wasm"
(cd packages/docx-react && bun x tsc --noEmit); echo "RESULT $? tsc react"
echo "== green: react"; bun test --isolate $T > g.log 2>&1; grep -E "$F" g.log | cut -c1-200; grep -nE "^[-+] |^Expected|^Received|rror:" g.log | grep -v "::error" | cut -c1-200 | uniq | head -50
echo "== red: react without the prop plumbing"; git checkout -q 3ffcd76ec0 -- packages/docx-react/src/components/DocxEditor/hooks packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/DocxEditor.tsx; bun test --isolate $T > r.log 2>&1; grep -E "$F" r.log | cut -c1-200; grep -E "^[-+] +[0-9]+,|^[-+] .*name" r.log | sort | uniq -c; git checkout -q HEAD -- packages/docx-react
echo "== native"; (cd bindings/docx-native && ../../node_modules/.bin/napi build --platform && bun run build:js) > n.log 2>&1; echo "RESULT $? napi"; grep -iE "error" n.log | head
bun test bindings/engine-parity/docx.test.ts > p.log 2>&1; echo "RESULT $? parity"; grep -E "^\(fail\)|localized_normal|^ *[0-9]+ (pass|fail|skip)$|^error" p.log | cut -c1-250 | head -30
