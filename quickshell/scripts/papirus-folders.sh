#!/bin/sh
# Papirus-Dark folder icons in the theme's colour, for the file manager and
# every other app that shows folders: builds a user-local overlay theme at
# ~/.local/share/icons/Papirus-Dark — same theme name, so it merges with (and
# shadows) the system one — whose folder* symlinks point at <color> variants.
# Everything else falls through to the system theme. A no-op when the colour
# already matches, so the shell can call it on every accent change.
# usage: papirus-folders.sh <color>      (a Papirus folder colour name)
#
# The system theme's size directories are themselves symlinks (64x64 ->
# ../Papirus/64x64), so this walks them by glob and re-aims each folder*
# symlink at an absolute path of the new colour — a relative target would
# resolve inside the overlay, where the coloured variants don't exist.
color=$1
[ -n "$color" ] || exit 0
src=/usr/share/icons/Papirus-Dark
dst=$HOME/.local/share/icons/Papirus-Dark

cur=$(basename "$(readlink "$src/64x64/places/folder.svg")")            # e.g. folder-blue.svg
syscur=${cur%.svg}                                                      # the system theme's colour
cur=$syscur
[ -L "$dst/64x64/places/folder.svg" ] && cur=$(basename "$(readlink "$dst/64x64/places/folder.svg")") && cur=${cur%.svg}
[ "$cur" = "folder-$color" ] && [ -e "$dst/64x64/places/folder.svg" ] && exit 0

mkdir -p "$dst"
[ -f "$dst/index.theme" ] || cp "$src/index.theme" "$dst/index.theme"

for d in "$src"/*/places; do
    [ -d "$d" ] || continue
    for f in "$d"/folder* "$d"/gtk-directory* "$d"/inode-directory* "$d"/gnome-fs-directory*; do
        [ -L "$f" ] || continue
        base=$(basename "$(readlink "$f")")
        suffix=${base#"$syscur"}
        if [ "$suffix" = "$base" ]; then
            # an alias one hop away (gtk-directory -> folder.svg -> folder-<color>.svg)
            hop=$(basename "$(readlink "$d/$base" 2>/dev/null)")
            suffix=${hop#"$syscur"}
            [ "$suffix" = "$hop" ] && continue
        fi
        case "$suffix" in
            .svg) new="folder-$color.svg" ;;
            -*)   new="folder-$color$suffix" ;;
            *)    continue ;;
        esac
        rel=${f#"$src"/}
        mkdir -p "$dst/${rel%/*}"
        ln -sfn "$d/$new" "$dst/$rel"
    done
done
