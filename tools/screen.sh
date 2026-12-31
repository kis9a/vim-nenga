#!/bin/sh
# The screen tests, in parts side by side.  usage: tools/screen.sh [vim|nvim path] [host vim]
cd "$(dirname "$0")/.." || exit 1
NENGA_EDITOR=${1:-vim}
export NENGA_EDITOR
host=${2:-vim}
out=$(mktemp -d)
parts=6
for i in $(seq $parts); do
  { NENGA_PART=$i/$parts "$host" -Nu NONE -i NONE -n -es -S tools/screen.vim </dev/null >"$out/$i" 2>&1 || echo "part $i failed" >>"$out/failed"; } &
done
wait
cat "$out"/[0-9]*
if [ -e "$out/failed" ]; then cat "$out/failed"; rm -r "$out"; exit 1; fi
rm -r "$out"
