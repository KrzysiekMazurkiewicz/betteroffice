export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off CARGO_TERM_COLOR=never
bun run build:docx-wasm > /tmp/w.txt 2>&1 || tail -40 /tmp/w.txt
python3 - <<'P'
p='packages/docx/src/yrs/residentCommandTextToTable.test.ts'
s=open(p).read()
a="    expect(execute(arm, command(arm, 'convertTableToText', { separator: ';' })).status).toBe('applied');\n    expect(order(await save(arm, bytes))).toBe(text);"
assert a in s
s=s.replace(a,"""    console.log('T', JSON.stringify(arm.engine.tablePayload('body', 0)));
    expect(execute(arm, command(arm, 'convertTableToText', { separator: ';' })).status).toBe('applied');
    console.log('S', JSON.stringify(arm.engine.storySegments('body')));
    expect(order(await save(arm, bytes))).toBe(text);""")
open(p,'w').write(s)
p='packages/docx/src/yrs/yrsToDocument.ts'
s=open(p).read()
a="  const nextPositions = new Array<number | undefined>(base.length);"
assert a in s
s=s.replace(a,"  console.log('K', JSON.stringify({keys, live: [...live], types: base.map((b) => b.type), projected: projected.map((b) => [b.type, projectedBlocks.get(b)?.replaced, projectedBlocks.get(b)?.sessionKey])}));\n"+a)
open(p,'w').write(s)
P
echo "== check dbg"
bun test --isolate packages/docx/src/yrs/residentCommandTextToTable.test.ts -t 'a bookmark around the text' 2>&1 | cut -c1-3000 | head -80
exit 0
