export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
bun run build:docx-wasm --parity > /tmp/w.txt 2>&1; grep -E "^error|Error" -A12 /tmp/w.txt | head -40
python3 - <<'P'
import re
p='packages/docx/src/yrs/tableCommandBreaksSave.test.ts';s=open(p).read()
i=s.index("test(`a passage for one column that ends beside a line takes in no locked line"); j=s.index("test(`",i+10)
t=s[i:j]; h=t.index("const hidden"); e=t.index('\n',h)
t=t[:h]+"const hidden = cellOf(run('Seen'));"+t[e:]
t=t.replace("merged('<w:vMerge w:val=\"restart\"/>', 'high')","cellOf(run('high'))").replace("test(`a passage","test(`VARIANT a passage")
open('packages/docx/src/yrs/variantBreaksSave.test.ts','w').write(s[:i]+t+s[j:])
P
bun test --isolate packages/docx/src/yrs/tableCommandBreaksSave.test.ts packages/docx/src/yrs/variantBreaksSave.test.ts packages/docx/src/yrs/tableUnavailableWorker.test.ts packages/docx/src/yrs/tableUnavailableContainers.test.ts packages/docx/src/yrs/mergedLowerCellsSave.test.ts packages/docx-react/src/components/lockedNotice.test.ts packages/docx-react/src/components/DocxEditor/peerless/tableToTextDialog.test.tsx packages/docx-i18n $(ls packages/docx/src/yrs/*ermission*.test.ts packages/docx/src/yrs/*assage*.test.ts 2>/dev/null) > /tmp/o 2>&1; grep -E "VARIANT|^\(fail\)|^ *[0-9]+ (pass|fail)" /tmp/o | sort | uniq -c; grep -B14 "^(fail)" /tmp/o | head -60 | cut -c1-300
cargo fmt --all --check | head
cargo test --locked -p betteroffice-docx-edit --test table_unavailable_after_undo 2>&1 | tail -15
exit 0
