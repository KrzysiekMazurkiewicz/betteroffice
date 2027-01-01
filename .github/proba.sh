# zgodnosc.sh: probe for wyslij.sh. Prints the missing API snapshot changes as a patch, then checks the native binding against WASM.
r=0
bun scripts/api-surface.ts --write docx || r=1
echo "PATCH START"; git diff -- packages/docx/api | gzip -9 | base64 -w 0; echo; echo "PATCH END"
bun run build:docx-wasm --parity || r=1
bunx napi build --cwd bindings/docx-native --platform --release -- --locked || r=1
git diff --stat -- bindings packages/docx/src/wasm/generated
NODE_OPTIONS=--max-old-space-size=12000 bun run --cwd bindings/docx-native build:js || r=1
bun test bindings/engine-parity/docx.test.ts bindings/docx-native/index.test.ts bindings/docx-native/parity.test.ts 2>&1 | grep -v '^(pass)' | tail -60; [ ${PIPESTATUS[0]} = 0 ] || r=1
bun scripts/check-engine-surface.ts docx || r=1
exit $r
