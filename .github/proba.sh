export NODE_OPTIONS=--max-old-space-size=8192 CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_LTO=off
F=packages/docx-react/src/plugins/DocxEditorPlugins.test.tsx
side() {
  bun install --frozen-lockfile > i.log 2>&1; bun run build:docx-wasm > w.log 2>&1 || { tail -40 w.log; exit 1; }
  for load in 0 $(( $(nproc) * 2 )); do
    P=; for i in $(seq 1 $load); do (while :; do :; done) & P="$P $!"; done
    ok=0; bad=0
    for i in $(seq 1 30); do if bun test --isolate $F -t "one selection-settle after the quiet window" > t.log 2>&1; then ok=$((ok+1)); else bad=$((bad+1)); grep "(fail)" t.log | head -3; fi; done
    [ -n "$P" ] && kill $P; wait 2>/dev/null
    echo "RESULT $1 load=$load ok=$ok bad=$bad"
  done
}
side ours
git checkout -qf cca9d0c2b474c739c33159729ce9c3b13ffefb13 || exit 1
echo "now at $(git rev-parse HEAD)"
side main
