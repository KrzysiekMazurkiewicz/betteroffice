export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
F='^\((pass|fail)\)|^ *[0-9]+ (pass|fail|skip)$|^test result|^test .*FAILED|^error|panicked'
T=packages/docx-react/src/components/DocxEditor/localizedNormalName.test.tsx
cargo fmt --all --check > fmt.log; echo "RESULT $? fmt"; head -40 fmt.log
echo "== green: sessions"; cargo test --locked -p betteroffice-docx-edit --lib session:: 2>&1 | grep -E "$F" | head -30
bun run build:docx-wasm > wasm.log 2>&1; echo "RESULT $? wasm"; tail -3 wasm.log; git diff --stat -- packages/docx/src/wasm/generated
(cd packages/docx-react && bun x tsc --noEmit); echo "RESULT $? tsc react"
echo "== green: react"; bun test --isolate $T > g.log 2>&1; grep -E "$F" g.log | cut -c1-200; grep -nE "^error|^Expected|^Received|^[+-] |is not|rror:|at .*localizedNormal" g.log | cut -c1-200 | uniq | head -80
echo "== green: betteroffice-docx"; cargo test --locked --no-fail-fast -p betteroffice-docx > d.log 2>&1; echo "RESULT $? betteroffice-docx"; awk '/^test result/ {p+=$4; f+=$6; i+=$8} END {print "docx total",p,f,i}' d.log; grep -E "FAILED|panicked|^error" d.log | head; grep -E "localized|an_edited|a_later" d.log
cargo clippy --locked --all-targets -p betteroffice-docx -- -D warnings > c.log 2>&1; echo "RESULT $? clippy betteroffice-docx"; grep -A8 "^error" c.log | head -30
echo "== native"; bun scripts/check-engine-surface.ts docx 2>&1 | tail -5
(cd bindings/docx-native && ../../node_modules/.bin/napi build --platform) > n.log 2>&1; echo "RESULT $? napi"; tail -3 n.log; git diff --stat -- bindings/docx-native/index.d.ts
bun test bindings/engine-parity/docx.test.ts > p.log 2>&1; echo "RESULT $? parity"; grep -E "^\(fail\)|localized_normal|^ *[0-9]+ (pass|fail|skip)$" p.log | cut -c1-200 | head -20
echo "== red: react without the prop plumbing"; git checkout -q 3ffcd76ec0 -- packages/docx-react/src/components/DocxEditor/hooks packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/DocxEditor.tsx; bun test --isolate $T > r.log 2>&1; grep -E "$F" r.log | cut -c1-200; git checkout -q HEAD -- packages/docx-react
echo "== red: Document"; git checkout -q 34bbce5c3d -- crates/betteroffice-docx/src; cargo test --locked -p betteroffice-docx --test localized_normal 2>&1 | grep -E "$F|left:|right:"; git checkout -q HEAD -- crates/betteroffice-docx
echo "== red: sessions before the setter and before the exact styles path"; for f in session/mod.rs session/open.rs session/crdt.rs wasm.rs; do git checkout -q cba65528b0 -- crates/docx-edit/src/$f; done
sed -i 's/session.set_localized_normal_name(name);/let _ = name;/' crates/docx-edit/src/session/tests.rs
cargo test --locked --no-fail-fast -p betteroffice-docx-edit --lib -- localized_ compare_and_next_style 2>&1 | grep -E "$F|left:|right:|^test "
