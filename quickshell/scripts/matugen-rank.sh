#!/bin/sh
# matugen's ranked source colours of an image, most dominant first: one
# "<index><TAB>json>" line per index. The shell's theme engine
# (common/Themes.qml) reads them to find the most dominant colour that is
# neither grey nor black.
# usage: matugen-rank.sh <image> [first index]     (indexes run up to 4)
img=$1
from=${2:-0}
[ -f "$img" ] || exit 0
d=$(mktemp -d) || exit 1
trap 'rm -rf "$d"' EXIT
# matugen insists on a config with at least one template: give it a harmless one
printf 'x' > "$d/template"
printf '[config]\n[templates.probe]\ninput_path = "%s/template"\noutput_path = "%s/out"\n' "$d" "$d" > "$d/config.toml"
# the probes don't depend on each other: run them all at once
i=$from
while [ "$i" -le 4 ]; do
    matugen image "$img" -c "$d/config.toml" -j hex -q -m dark --source-color-index "$i" > "$d/$i" 2>/dev/null &
    i=$((i + 1))
done
wait
i=$from
while [ "$i" -le 4 ]; do
    # an index past the last ranked colour makes matugen exit with an error: nothing to print
    [ -s "$d/$i" ] && { printf '%s\t' "$i"; tr -d '\n' < "$d/$i"; echo; }
    i=$((i + 1))
done
