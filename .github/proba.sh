CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/tmp/b.log 2>&1 || tail -40 /tmp/b.log
(cd packages/docx-react && bun x tsc --noEmit && echo TSC ok)
bun test --isolate packages/docx-react packages/docx-i18n shared/i18n-glossary packages/docx/src/yrs/tableFormula.test.ts packages/docx/src/yrs/tableNumber.test.ts packages/docx/src/yrs/residentCommandTableFormulas.test.ts 2>&1 | grep -E '^\(fail\)|^ *[0-9]+ (pass|fail|skip|todo)|^Ran'
true
