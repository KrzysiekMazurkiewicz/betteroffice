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
    r=sh('CARGO_TERM_COLOR=never cargo '+args); print('exit',r.returncode); show(r.stdout,pat); return r.stdout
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
 'primitives':[(L,"    if aliases.is_empty() {\n        Cow::Borrowed(chains)","    if aliases.len() < 1000 {\n        Cow::Borrowed(chains)")],
 'one-name':[(SEED,".flat_map(|names| names.split(','))",".map(String::as_str)")],
 'early-stop':[(F,'.is_some_and(|(_, used)| used == key)','.is_some_and(|(_, used)| used == key || !used.is_empty())')],
 'none':[(B,"    for requirement in requirements.values_mut() {\n        let family = requirement.family.trim().to_lowercase();","    for requirement in requirements.values_mut().take(0) {\n        let family = requirement.family.trim().to_lowercase();"),(SEED,"        .filter_map(table_alternates)\n","        .filter_map(table_alternates)\n        .take(0)\n")],
}
def run(name,*checks):
    head('MUTATION '+name)
    for m in MUTS[name]: mut(*m)
    for c in checks: c()
    back()
def main():
    head('FMT'); r=sh('cargo fmt --all --check'); print('fmt',r.returncode,r.stdout[:3000])
    head('FACADE ALL TESTS'); o=cargo('test --locked --no-fail-fast -p betteroffice-docx --all-features',r'^test result|FAILED|panicked|^error')
    print('SUM',[sum(map(int,re.findall(rf'(\d+) {k};',o))) for k in ('passed','failed','ignored')])
    run('early-stop',facade)
    head('CLIPPY'); cargo('clippy --locked --all-targets --all-features -p betteroffice-docx -- -D warnings',r'^(warning|error)')
    for f in ('--features raster','--features pdf','--features raster,pdf','','--features fonts,fonts-latin,fonts-intl,fonts-cjk'):
        print(f or 'no features'); cargo(f'clippy --locked -p betteroffice-docx --no-default-features {f} -- -D warnings',r'^(warning|error)')
if __name__=='__main__': main()
PYEOF
python3 -u .git/probe.py
