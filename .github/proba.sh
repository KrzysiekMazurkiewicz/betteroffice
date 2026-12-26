python3 - <<'P'
import re
def e(p,a,b):
    s=open(p).read(); assert s.count(a)==1,(p,a); open(p,'w').write(s.replace(a,b))
e('crates/docx-layout/src/measure_blocks.rs','            (!nested)\n','            false\n')
e('crates/docx-layout/src/measure_blocks.rs','                exact_height,\n','                exact_height: tallest,\n')
e('packages/docx/src/yrs/residentCommandTables.ts','> MAX_TABLE_TWIPS)) return','> Infinity)) return')
P
cargo test --locked -p betteroffice-docx-edit --test table_equal_rows 2>&1 | grep -E "^test |panicked|are not|^error" 
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm >/dev/null 2>&1; echo build $?
bun test --isolate packages/docx/src/yrs/residentCommandTables.test.ts 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)"
git checkout -q HEAD~3 -- packages/docx-react/src/components/DocxEditor/peerless/shellController.ts
bun test --isolate packages/docx-react/src/components/DocxEditor/peerless/shellController.test.ts 2>&1 | grep -E "^\(fail\)|^ *[0-9]+ (pass|fail)"
