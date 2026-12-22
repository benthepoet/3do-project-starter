#!/bin/sh
# Boot the disc in headless Opera, hold right for half a second, and check
# that the square moved. Runs in the container: make smoke.
#   smoke.sh ISO OUTDIR
# Leaves log.txt, before.png and after.png in OUTDIR.
#
# When the game changes, change what this checks. Keep it checking something
# the player would notice, not only that the disc boots.
set -eu
iso=$1
out=$2
here=$(dirname "$0")

rm -rf "$out"
mkdir -p "$out/sys"
status=0
# Booting takes about 600 frames.
build/tools/oprun --core "$OPERA_CORE" --system "$out/sys" --iso "$iso" \
  --log "$out/log.txt" --frames 1500 --wall-timeout 300 \
  --press 1000:5:a --press 1100:30:right --press 1200:5:a \
  --shot 1050:"$out/before.rgb555" --shot 1250:"$out/after.rgb555" \
  > "$out/oprun.txt" 2>&1 || status=$?

fail() {
  echo "smoke: FAILED: $1" >&2
  echo "--- end of $out/log.txt" >&2
  tail -n 20 "$out/log.txt" >&2
  exit 1
}

[ "$status" -eq 0 ] || fail "oprun exited with $status (see $out/oprun.txt)"
for shot in before after; do
  python3 "$here/shot2png.py" "$out/$shot.rgb555" "$out/$shot.png"
done
grep -q 'game: ready' "$out/log.txt" || fail "the program never got ready"
if grep -q 'game: FAILED' "$out/log.txt"; then fail "the program reported an error"; fi

xs=$(sed -n 's/.*game: pos \([0-9]*\) .*/\1/p' "$out/log.txt" | tr '\n' ' ')
# shellcheck disable=SC2086 # split into words on purpose
set -- $xs
[ $# -eq 2 ] || fail "expected 2 position lines, got $#"
[ "$2" -gt "$1" ] || fail "holding right moved x from $1 to $2"
if cmp -s "$out/before.rgb555" "$out/after.rgb555"; then
  fail "the picture did not change"
fi
echo "smoke: ok (x moved from $1 to $2; pictures in $out)"
