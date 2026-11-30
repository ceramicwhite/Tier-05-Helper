#!/usr/bin/env bash
# Builds dist/T05Calc-<version>.zip: one top-level T05Calc/ folder, ready to unzip into
# World of Warcraft\<flavor>\Interface\AddOns on any OS. The addon is the repository's root, so the folder is staged from the TOC,
# the files it loads, and the license, README and changelog (the same files .pkgmeta keeps in CurseForge's zip).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
toc="$root/T05Calc.toc"
version="$(sed -n 's/^## Version: *//p' "$toc" | tr -d '\r')"
out="$root/dist/T05Calc-$version.zip"

files=(T05Calc.toc LICENSE README.md CHANGELOG.md)
# the textures: the addon's logo and the minimap button's icon
while IFS= read -r f; do files+=("$f"); done < <(cd "$root" && find Media -type f -name '*.tga' | sort)
missing=0
for f in "${files[@]}"; do
  [ -f "$root/$f" ] || { echo "$f is missing" >&2; missing=1; }
done
# Every file the TOC loads must exist, or the addon would load half-built.
while IFS= read -r f; do
  p="${f//\\//}"   # the TOC uses WoW-style backslashes
  [ -f "$root/$p" ] || { echo "TOC lists a missing file: $f" >&2; missing=1; }
  files+=("$p")
done < <(grep -v '^#' "$toc" | grep -v '^[[:space:]]*$' | tr -d '\r')
[ "$missing" = 0 ] || exit 1

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
for f in "${files[@]}"; do
  mkdir -p "$stage/T05Calc/$(dirname "$f")"
  cp "$root/$f" "$stage/T05Calc/$f"
done

mkdir -p "$root/dist"
rm -f "$out"
(cd "$stage" && zip -rqX "$out" T05Calc)
echo "$out"
unzip -l "$out" | tail -1
