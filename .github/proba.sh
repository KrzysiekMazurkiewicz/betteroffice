export CARGO_INCREMENTAL=1; cat > .git/probe.py <<'PYEOF'
import subprocess,re
def sh(c): return subprocess.run(['bash','-c',c],text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
R='packages/docx-react/src/components/DocxEditor'
MAIN='93bd52f3b0'
TS=f'packages/docx/src/layout/measure/rustMeasureSource.test.ts packages/docx/src/yrs/fontTableAlternates.test.ts {R}/peerless/workerFonts.test.ts {R}/peerless/PeerlessDocxEditor.fonts.test.tsx'
def head(t): print('\n##',t,flush=True)
def show(out,pat,n=60):
    for l in [l for l in out.splitlines() if re.search(pat,l)][:n]: print(l)
    print(end='',flush=True)
def ts(full=False):
    r=sh(f'bun test --isolate {TS}'); show(r.stdout, r'^\(fail\)|^ *\d+ (pass|fail|skip)|error:'+('|Expected|Received|^\\s+at ' if full else ''))
def cargo(args,pat=r'^test .*(ok|FAILED)$|^test result|^error|panicked'):
    r=sh('cargo '+args); print('exit',r.returncode); show(r.stdout,pat); return r.stdout
facade=lambda: cargo('test --locked -p betteroffice-docx --lib font_table_tests')
edit=lambda: cargo('test --locked -p betteroffice-docx-edit --lib -- alternates condensed_fonts')
saved={}
def mut(f,a,b):
    s=open(f).read(); assert s.count(a)==1,(f,a,s.count(a)); saved.setdefault(f,s); open(f,'w').write(s.replace(a,b))
def back():
    for f,s in saved.items(): open(f,'w').write(s)
    saved.clear()
D='packages/docx/src/layout/measure/'
M=D+'rustMeasureSource.ts'; F='crates/betteroffice-docx/src/font.rs'; L='crates/betteroffice-docx/src/render_layout.rs'; SEED='crates/docx-edit/src/seed.rs'; B='crates/docx-layout/src/measure_blocks.rs'
OWN_TS="    if (hosted?.has(own.family.trim().toLowerCase()) || registry.getCachedFamilyFace(own.family, bold, italic) !== undefined) return own;\n"
MUTS={
 'ts-own':[(M,OWN_TS,'')],
 'ts-exact':[(M,'exactAlternates ? registry.isFamilyFaceSupplied','exactAlternates && false ? registry.isFamilyFaceSupplied')],
 'own':[(F,"            .is_some()\n        {\n            return None;","            .is_some()\n            && need.alternates.is_empty()\n        {\n            return None;"),(F,"need.alternates.is_empty() || self.own_chain(&key).is_some()","need.alternates.is_empty()")],
 'exact':[(F,"(!need.exact_alternates || self.stand_in_for(&key).is_none())","(!need.exact_alternates || self.stand_in_for(&key).is_none() || !need.alternates.is_empty())")],
 'primitives':[(L,"    if aliases.is_empty() {\n        Cow::Borrowed(chains)","    if aliases.values().all(|(_, used)| used.used != ooxml_text::BASE_LATIN_FAMILY) {\n        Cow::Borrowed(chains)")],
 'one-name':[(SEED,".flat_map(|names| names.split(','))",".map(String::as_str)")],
 'none':[(B,"    for requirement in requirements.values_mut() {\n        let family = requirement.family.trim().to_lowercase();","    for requirement in requirements.values_mut().take(0) {\n        let family = requirement.family.trim().to_lowercase();"),(SEED,"        .filter_map(table_alternates)\n","        .filter_map(table_alternates)\n        .take(0)\n")],
}
def run(name,*checks):
    head('MUTATION '+name)
    for m in MUTS[name]: mut(*m)
    for c in checks: c()
    back()
def main():
    print(sh('df -h . | tail -1').stdout)
    head('ENGINE'); r=sh('CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off bun run build:docx-wasm'); print('wasm',r.returncode); r.returncode and print(r.stdout[-3000:])
    head('TS WITH FIX'); ts(True)
    head('TS WITH SOURCE OF MAIN')
    for f in (M,D+'fontRegistry.ts'):
        saved[f]=open(f).read(); open(f,'w').write(sh(f'git show {MAIN}:{f}').stdout)
    ts(); back()
    run('ts-own',ts); run('ts-exact',ts)
    head('FACADE ALL TESTS'); o=cargo('test --locked --no-fail-fast -p betteroffice-docx --all-features',r'^test result|FAILED|panicked|^error')
    print('SUM',[sum(map(int,re.findall(rf'(\d+) {k};',o))) for k in ('passed','failed','ignored')])
    head('EDIT WITH FIX'); edit()
    run('own',facade); run('exact',facade); run('primitives',facade); run('one-name',edit,facade); run('none',edit,facade)
    head('CLIPPY')
    cargo('clippy --locked --all-targets --all-features -p betteroffice-docx -- -D warnings',r'^(warning|error)|-->')
    for f in ('--features raster','--features pdf','--features raster,pdf','','--features fonts,fonts-latin,fonts-intl,fonts-cjk'):
        print(f); cargo(f'clippy --locked -p betteroffice-docx --no-default-features {f} -- -D warnings',r'^(warning|error)|-->')
    print(sh('df -h . | tail -1; git status --short | head').stdout)
if __name__=='__main__': main()
PYEOF
python3 -u .git/probe.py
