export CARGO_PROFILE_DEV_DEBUG=0 CARGO_PROFILE_TEST_DEBUG=0
f=0
run() { echo "::group::$1"; shift; "$@"; local s=$?; echo "::endgroup::"; echo "RESULT $s $*"; [ $s = 0 ] || f=1; }
run fmt cargo fmt --all --check
CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
run generated git diff --exit-code -- packages/docx/src/wasm/generated
run shared bun run typecheck:shared
run agents bun run build:agents
run types bun run --filter './packages/*' typecheck
run api bun scripts/api-surface.ts --check docx
run clippy cargo clippy --locked -p betteroffice-docx-parse -p betteroffice-docx-edit -p betteroffice-docx --all-targets -- -D warnings
D=packages/docx/src/yrs; cp $D/trackedInlineContentSave.test.ts $D/granice.test.ts
cat >> $D/granice.test.ts <<'EOF'
for (const alone of [false, true]) describe(`LIMITS alone=${alone}`, () => {
  beforeEach(() => readFieldsInChanges?.(alone));
  afterEach(() => readFieldsInChanges?.(false));
  const P = run('<w:br w:type="page"/>');
  const nest = (x: string) => `<w:ins w:id="12" w:author="Alice"><w:del w:id="13" w:author="Bob">${x}</w:del></w:ins>`;
  for (const [n, x, re] of [['break', P, /<w:br\b/g], ['break+text', dt('gone') + P, /<w:br\b/g], ['commentRef', dt('gone') + COMMENT_REFERENCE, /<w:commentReference\b/g]] as const)
    it(`nested ${n}`, async () => {
      const src = docx(`<w:p w14:paraId="1A2B3C02">${t('A')}${nest(x)}${t('C')}</w:p><w:p w14:paraId="1A2B3C03">${n === 'commentRef' ? COMMENTED : t('B')}</w:p>`);
      const xml = part(await typedAndSaved(src, 'X'), 'word/document.xml');
      console.log(`LIMIT alone=${alone} nested ${n} left=${count(xml, re)} :: ${body(xml).slice(0, 700)}`);
    });
  for (const c of [INS, DEL]) for (const how of ['accept', 'reject'] as const) it(`lone ${c.tag} ${how}`, async () => {
    const session = await opened(docx(`<w:p w14:paraId="1A2B3C02">${t('A')}${tracked(c, P)}${t('C')}</w:p><w:p w14:paraId="1A2B3C03">${t('B')}</w:p>`));
    const revs = session.listRevisions();
    let note = `revisions=${revs.length}`;
    try { if (revs[0]) session[`${how}Change`]({ revisionId: revs[0].revisionId }); else session[`${how}Change`]({ revisionId: c.id }); } catch (e) { note += ` threw ${e}`; }
    const xml = part(await save(session), 'word/document.xml');
    console.log(`LIMIT alone=${alone} lone ${c.tag} ${how} ${note} :: ${body(xml).slice(0, 500)}`);
  });
});
EOF
bun test --isolate ./$D/granice.test.ts -t LIMITS > granice.log 2>&1; grep -E "LIMIT |error|[0-9]+ (pass|fail)" granice.log; rm $D/granice.test.ts
find packages/docx/src/yrs packages/docx/src/docx packages/docx-react/src/components/DocxEditor/peerless packages/docx-react/src/components/toolbar packages/docx-react/src/commands -type f \( -name '*.test.ts' -o -name '*.test.tsx' \) | sort > testy.txt; wc -l testy.txt
for g in 0 1 2; do awk -v g=$g 'NR%3==g{print "./"$0}' testy.txt > grupa$g.txt; (bun test --isolate $(cat grupa$g.txt) > bun$g.log 2>&1; echo $? > bun$g.kod) & done; wait
for g in 0 1 2; do echo "::group::bun $g"; cat bun$g.log; echo "::endgroup::"; s=$(cat bun$g.kod); echo "RESULT $s bun group $g"; [ $s = 0 ] || f=1; done
echo "BUN TOTAL pass $(cat bun?.log | grep -oE '^ *[0-9]+ pass$' | awk '{s+=$1} END{print s}') fail $(cat bun?.log | grep -oE '^ *[0-9]+ fail$' | awk '{s+=$1} END{print s+0}')"
for p in betteroffice-docx-parse betteroffice-docx betteroffice-docx-edit; do cargo test --locked --no-fail-fast -p $p; s=$?; echo "RESULT $s $p"; [ $s = 0 ] || f=1; done
exit $f
