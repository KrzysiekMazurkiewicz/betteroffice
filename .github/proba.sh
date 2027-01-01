CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm --parity > build.log 2>&1 || { tail -40 build.log; exit 1; }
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
