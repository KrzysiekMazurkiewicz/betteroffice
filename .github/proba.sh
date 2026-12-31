CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm > build.log 2>&1 || { tail -40 build.log; exit 1; }
F=packages/docx/src/yrs/ids3642.test.ts
sed '/^for (const /,$d' packages/docx/src/yrs/trackedRowPairSaves.test.ts > $F
cat >> $F <<'T'
test('ids', async () => {
  for (const kind of ['table', 'rows'] as const) for (const route of ['minimal', 'full'] as const) {
    const session = await open(source(table([false, false, false])));
    if (kind === 'table') session.deleteTable({ story: 'body', tableIndex: 0 }, carol);
    else session.deleteRow({ anchor: { story: 'body', tableIndex: 0, row: 0, cell: 0 }, head: { story: 'body', tableIndex: 0, row: 1, cell: 0 } } as never, carol);
    const saved = route === 'minimal' ? (await save(session)).bytes : new Uint8Array(await saveEditorDocument(session,
      { ...yrsToDocument(session, session.materializeDocx()!), originalBuffer: undefined }, []));
    console.log('IDS', kind, route, JSON.stringify(xml(saved).match(/<w:del [^>]*>/g)));
  }
});
T
bun test --isolate $F 2>&1 | grep -E 'IDS|error|^ *[0-9]+ (pass|fail)' | head -40
