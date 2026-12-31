export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
T=packages/docx/src/yrs/trackedInlineContentSave.test.ts
extra() { python3 - "$1" <<'E'
import sys
p='packages/docx/src/yrs/trackedInlineContentSave.test.ts'; s=open(p).read()
if sys.argv[1]=='main': s=s.replace('    if (alone) it(name, run);','    it(name, run);')
m="  const linkText = (xml: string) =>"
assert s.count(m)==1
s=s.replace(m,'''  for (const [name, inner] of Object.entries({ middle: t('One') + PAGE + COLUMN + t('end'), end: t('One') + PAGE })) {
    it(`EXTRA split before plain breaks, ${name}`, async () => {
      const session = await opened(docx(numbered(1, inner) + numbered(2, t('Two')) + numbered(3, t('Three'))));
      session.splitParagraph({ story: 'body', ...at(1, 1) });
      expect(lines(part(await save(session), 'word/document.xml')).map(render)).toEqual(['O', name === 'end' ? 'ne[br]' : 'ne[br][br]end', 'Two', 'Three']);
    });
  }
  it('EXTRA accept a deleted break in a control', async () => {
    const xml = await resolved(docx(numbered(1, t('One') + control(t('In') + tracked(DEL, dt('gone') + PAGE) + t('Sdt')) + t('end')) + numbered(2, t('Two'))), 'accept', 'Grace');
    expect(render(body(xml))).toBe('OneInSdtendTwo');
  });
  it('EXTRA a link of two runs in an insertion', async () => {
    const xml = part(await typedInto(docx(numbered(1, t('Head') + inserted(t('a') + `<w:hyperlink w:anchor="top">${t('P') + t('Q')}</w:hyperlink>` + t('b')))), 'x', '10000001'), 'word/document.xml');
    expect(count(xml, /<w:hyperlink /g)).toBe(1);
  });
'''+m)
open(p,'w').write(s)
E
}
D='^\(fail\)|^error|^Expected|^Received|^[+-] |^packages'
extra ours
cargo clippy --locked --all-targets -p betteroffice-docx-parse -p betteroffice-docx-edit -- -D warnings > clippy.log 2>&1 || { grep -E -A14 '^(error|warning)' clippy.log | head -120; }
bun run build:docx-wasm --parity > wasm.log 2>&1 || { grep -A14 '^error' wasm.log | head -200; tail -20 wasm.log; exit 1; }
bun run typecheck:shared > tc.log 2>&1; (cd packages/docx && bunx tsc --noEmit) >> tc.log 2>&1; echo "=== TYPES"; grep -E 'error' tc.log | head -40
bun test --isolate packages/docx/src/yrs/tracked packages/docx/src/yrs/projection packages/docx/src/yrs/rawInlines packages/docx/src/yrs/nativeSessionSave packages/docx/src/yrs/sectionSavePlan > ts.log 2>&1
echo "=== LIST"; grep -E '^\(fail\)' ts.log | sort -u; tail -6 ts.log
echo "=== DETAILS"; grep -vE '^\(pass\)|^ *[0-9]+ \||^ +\^|^$' ts.log | grep -E "$D" | cut -c1-1500 | head -500
cargo test --locked -p betteroffice-docx-parse --lib serializer > rust.log 2>&1
echo "=== RUST"; grep -E '^test .*FAILED|panicked at' -A6 rust.log | head -120; grep -E '^test result' rust.log | grep -v ' 0 failed'
echo "=== MAIN"; git checkout -q -- $T; cp $T ours.ts
git fetch -q --depth=1 origin a8809b2b65c9a2dbd527674788cbd8dce579a4a8 && git checkout -q FETCH_HEAD -- crates packages || exit 1
test -z "$(git grep -c carry_by_id FETCH_HEAD -- crates)" && echo 'main code confirmed'
grep -c carry_by_id crates/docx-parse/src/serializer/s13.rs crates/docx-parse/src/serializer/mod.rs
cp ours.ts $T; extra main
bun run build:docx-wasm > wasm2.log 2>&1 || { grep -A14 '^error' wasm2.log | head -60; exit 1; }
bun test --isolate $T > main.log 2>&1
grep -E '^\(fail\)' main.log | sort -u | sed 's/ \[[0-9.]*ms\]//'; tail -6 main.log
echo "=== MAIN EXTRA"; grep -B25 -E '^\(fail\).*(EXTRA|control behind|others can have open)' main.log | grep -E "$D" | cut -c1-700 | head -700
echo "=== END"
