base64 -d > /tmp/sym.py <<'X'
aW1wb3J0IHN5cyxqc29uLHJlLHN1YnByb2Nlc3MsY29sbGVjdGlvbnMKZGVmIGxlYihiLGkpOgogICAgcj1zPTAKICAgIHdoaWxlIFRydWU6CiAgICAgICAgYz1iW2ldO2krPTE7cnw9KGMmMTI3KTw8cztzKz03CiAgICAgICAgaWYgYzwxMjg6cmV0dXJuIHIsaQpkZWYgbG9hZChwKToKICAgIGI9b3BlbihwLCdyYicpLnJlYWQoKTtpPTg7aW1wPTA7c2l6ZXM9W107bmFtZXM9e307c2VjPWNvbGxlY3Rpb25zLkNvdW50ZXIoKQogICAgd2hpbGUgaTxsZW4oYik6CiAgICAgICAgdD1iW2ldO24saT1sZWIoYixpKzEpO2U9aStuO2o9aTtsYWJlbD1zdHIodCkKICAgICAgICBpZiB0PT0yOgogICAgICAgICAgICBjLGo9bGViKGIsaikKICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoYyk6CiAgICAgICAgICAgICAgICBmb3IgXyBpbiByYW5nZSgyKToKICAgICAgICAgICAgICAgICAgICBsLGo9bGViKGIsaik7ais9bAogICAgICAgICAgICAgICAgaz1iW2pdO2orPTEKICAgICAgICAgICAgICAgIGlmIGs9PTA6IGltcCs9MTtfLGo9bGViKGIsaikKICAgICAgICAgICAgICAgIGVsaWYgaz09MToKICAgICAgICAgICAgICAgICAgICBqKz0xO2Y9YltqXTtqKz0xO18saj1sZWIoYixqKQogICAgICAgICAgICAgICAgICAgIGlmIGYmMTpfLGo9bGViKGIsaikKICAgICAgICAgICAgICAgIGVsaWYgaz09MjoKICAgICAgICAgICAgICAgICAgICBmPWJbal07ais9MTtfLGo9bGViKGIsaikKICAgICAgICAgICAgICAgICAgICBpZiBmJjE6XyxqPWxlYihiLGopCiAgICAgICAgICAgICAgICBlbGlmIGs9PTM6IGorPTIKICAgICAgICBlbGlmIHQ9PTEwOgogICAgICAgICAgICBjLGo9bGViKGIsaikKICAgICAgICAgICAgZm9yIF8gaW4gcmFuZ2UoYyk6CiAgICAgICAgICAgICAgICBsLGo9bGViKGIsaik7c2l6ZXMuYXBwZW5kKGwpO2orPWwKICAgICAgICBlbGlmIHQ9PTA6CiAgICAgICAgICAgIGwsaj1sZWIoYixqKTtsYWJlbD0nYzonK2JbajpqK2xdLmRlY29kZSgpO2orPWwKICAgICAgICAgICAgaWYgbGFiZWw9PSdjOm5hbWUnOgogICAgICAgICAgICAgICAgd2hpbGUgajxlOgogICAgICAgICAgICAgICAgICAgIGs9YltqXTtsLGo9bGViKGIsaisxKTtxPWo7ais9bAogICAgICAgICAgICAgICAgICAgIGlmIGs9PTE6CiAgICAgICAgICAgICAgICAgICAgICAgIGMscT1sZWIoYixxKQogICAgICAgICAgICAgICAgICAgICAgICBmb3IgXyBpbiByYW5nZShjKToKICAgICAgICAgICAgICAgICAgICAgICAgICAgIHgscT1sZWIoYixxKTtsLHE9bGViKGIscSk7bmFtZXNbeF09YltxOnErbF0uZGVjb2RlKCd1dGY4JywncmVwbGFjZScpO3ErPWwKICAgICAgICBzZWNbbGFiZWxdKz1uO2k9ZQogICAgcmF3PVtuYW1lcy5nZXQoaW1wK2ssJz8nKSBmb3IgayBpbiByYW5nZShsZW4oc2l6ZXMpKV0KICAgIG91dD1zdWJwcm9jZXNzLnJ1bihbJ2MrK2ZpbHQnLCctLWZvcm1hdD1ydXN0J10saW5wdXQ9J1xuJy5qb2luKHJhdyksY2FwdHVyZV9vdXRwdXQ9VHJ1ZSx0ZXh0PVRydWUpLnN0ZG91dC5zcGxpdCgnXG4nKQogICAgZj1jb2xsZWN0aW9ucy5Db3VudGVyKCkKICAgIGZvciBuLHMgaW4gemlwKG91dCxzaXplcyk6IGZbcmUuc3ViKHInOjpoWzAtOWEtZl17MTZ9JHxcW1swLTlhLWZdezgsMTZ9XF0nLCcnLG4pXSs9cwogICAgcmV0dXJuIGRpY3Qoc2VjPXtrOnYgZm9yIGssdiBpbiBzZWMuaXRlbXMoKSBpZiBrIGluKCcxMCcsJzExJyl9LGY9ZikKaWYgc3lzLmFyZ3ZbMV09PSdsb2FkJzoganNvbi5kdW1wKGxvYWQoc3lzLmFyZ3ZbMl0pLG9wZW4oc3lzLmFyZ3ZbM10sJ3cnKSkKZWxzZToKICAgIGE9anNvbi5sb2FkKG9wZW4oc3lzLmFyZ3ZbMl0pKTtiPWpzb24ubG9hZChvcGVuKHN5cy5hcmd2WzNdKSk7dGFnPXN5cy5hcmd2WzRdO3RvcD1pbnQoc3lzLmFyZ3ZbNV0pCiAgICBwcmludCgnU1lNJyx0YWcsJ2NvZGUnLGJbJ3NlYyddWycxMCddLWFbJ3NlYyddWycxMCddLCdkYXRhJyxiWydzZWMnXVsnMTEnXS1hWydzZWMnXVsnMTEnXSwnKGJlZm9yZSB3YXNtLW9wdCknKQogICAgZD17azpiWydmJ10uZ2V0KGssMCktYVsnZiddLmdldChrLDApIGZvciBrIGluIHNldChhWydmJ10pfHNldChiWydmJ10pfQogICAgbW9kcz1jb2xsZWN0aW9ucy5Db3VudGVyKCkKICAgIGZvciBrLHYgaW4gZC5pdGVtcygpOgogICAgICAgIG09cmUuc2VhcmNoKHInKGRvY3hfZWRpdHxkb2N4X3BhcnNlfGRvY3hfbGF5b3V0fG9veG1sX1x3K3xzZXJkZVx3KnxyZWdleFx3Knxjb3JlfGFsbG9jfHN0ZHx5cnN8aGFzaGJyb3duKSg6Olx3Kyk/JyxrKTttb2RzW20uZ3JvdXAoMCkgaWYgbSBlbHNlICdvdGhlciddKz12CiAgICBwcmludCgnU1lNIG1vZHMnLCcsICcuam9pbihmJ3trfSB7djorfScgZm9yIGssdiBpbiBzb3J0ZWQobW9kcy5pdGVtcygpLGtleT1sYW1iZGEgeDotYWJzKHhbMV0pKVs6MTRdKSkKICAgIGZvciBrLHYgaW4gc29ydGVkKGQuaXRlbXMoKSxrZXk9bGFtYmRhIHg6LXhbMV0pWzp0b3BdOiBwcmludCgnU1lNICArJyx2LCduZXcnIGlmIGsgbm90IGluIGFbJ2YnXSBlbHNlICdncmV3JyxrWzoyMzBdKQogICAgZm9yIGssdiBpbiBzb3J0ZWQoZC5pdGVtcygpLGtleT1sYW1iZGEgeDp4WzFdKVs6Nl06IHByaW50KCdTWU0gIC0nLHYsa1s6MTYwXSkK
X
ALL='3394 3419 3427 3429 3430 3447 3552 3585 3598 3601 3607 3615 3637 3639 3640 3641 3642 3643 3644 3660'
ORDER='3394 3419 3427 3429 3430 3447 3552 3585 3598 3601 3607 3615 3637 3641 3642 3643 3639 3640 3644 3660'
LIMIT=2700 TOP=14 LANE1='main 3552 3585 3598 3601 3615 3641 3660 3642' LANE2='3394 3419 3427 3429 3430 3447 3607 3643 3644'
# sizes of the published docx-edit module for each PR merged with main
unset CARGO_PROFILE_RELEASE_CODEGEN_UNITS CARGO_PROFILE_DEV_DEBUG CARGO_PROFILE_TEST_DEBUG
START=$SECONDS; M=93bd52f3b01ec65b53c4a8af0cb2851b925aadfa; R=https://github.com/openooxml/betteroffice
nproc; free -g | sed -n 2p; df -h / | tail -1
git fetch -q $R main $(for n in $ALL; do echo refs/pull/$n/head:refs/pr/$n; done) || echo "FETCH FAILED"
git config user.name probe; git config user.email probe@example.com
tree() { # name -> commit
  case $1 in
    main) echo $M;;
    all*) cat /tmp/$1.commit;;
    *) t=$(git merge-tree --write-tree $M refs/pr/$1 2>/dev/null) || { echo "CONFLICT $1" >&2; return 1; }; git commit-tree $(echo "$t" | head -1) -p $M -m x;;
  esac; }
combine() { # name, PRs in order: keeps those whose crates merge cleanly
  local A=$M n o t c in= out= name=$1; shift
  for n in $@; do o=$(git merge-tree --write-tree --name-only $A refs/pr/$n 2>/dev/null); t=$(echo "$o" | head -1); c=$(echo "$o" | sed '1d;/^$/,$d' | grep -E '^crates|^Cargo')
    if [ -z "$c" ]; then A=$(git commit-tree $t -p $A -p refs/pr/$n -m x); in="$in $n"; else out="$out $n"; fi; done
  echo $A > /tmp/$name.commit; echo "$out" > /tmp/$name.out; echo "COMBINED $name:$in | left out:$out"; }
combine all1 $ORDER; combine all2 $(cat /tmp/all1.out)
mod() { # lane name crate module features
  local L=$1 n=$2 c=$3 m=$4; shift 4; local O=/tmp/out-$n-$m
  ( cd /tmp/$L && CARGO_TARGET_DIR=/tmp/$L-t wasm-pack build /tmp/$L/crates/$c --release --target web --out-name $m --out-dir $O -- --locked "$@" ) > /tmp/$L.log 2>&1 || { echo "BUILD FAILED $n $m"; grep -E "^error" -A6 /tmp/$L.log | head -30; return 1; }
  echo "SIZE $n $m $(stat -c %s $O/${m}_bg.wasm) $(gzip -9c $O/${m}_bg.wasm | wc -c) t=$((SECONDS-START))"; }
lane() { L=$1; shift; git worktree add -q --detach /tmp/$L $M
  for n in $@; do [ $((SECONDS-START)) -gt $LIMIT ] && { echo "NOT DONE $n"; continue; }
    x=${n#o:}; C=$(tree $x) || continue; git -C /tmp/$L switch -q --detach $C || { echo "SWITCH FAILED $x"; continue; }
    if [ $x = $n ]; then mod $L $x docx-edit docx_edit --features wasm,tiff,metafile,heap-stats && python3 /tmp/sym.py load $(ls -t /tmp/$L-t/wasm32-unknown-unknown/release/*.wasm | head -1) /tmp/sym-$x.json
    else mod $L $x docx-parse docx_parse --features wasm-layout,tiff,metafile; mod $L $x docx-layout docx_query --features wasm-query; mod $L $x ooxml-font-preflight docx_preflight --no-default-features --features wasm,docx; fi
  done; }
lane l1 $LANE1 & lane l2 $LANE2 & wait
df -h / | tail -1
for f in /tmp/sym-*.json; do n=${f#/tmp/sym-}; n=${n%.json}; [ $n = main ] || [ ! -f /tmp/sym-main.json ] || python3 /tmp/sym.py diff /tmp/sym-main.json $f $n $TOP; done
