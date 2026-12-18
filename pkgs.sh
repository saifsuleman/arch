#!/usr/bin/env bash
# Compare installed packages with the lists in packages/.
#   ./pkgs.sh          show the differences
#   ./pkgs.sh list     print the repo packages this machine should have
#   ./pkgs.sh add      add unlisted packages to common.txt and aur.txt
#   ./pkgs.sh prune    uninstall unlisted packages (pacman asks first)
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$(readlink -f "$0")")"

wanted() {
  local group
  ./hardware.sh | while read -r group; do cat "packages/$group.txt"; done | sort -u
}
[[ ${1:-} == list ]] && { wanted; exit 0; }

listed=$(wanted)
aur=$(sort -u packages/aur.txt)
extra=$(comm -13 <(echo "$listed") <(pacman -Qqen | sort))
extra_aur=$(comm -13 <(echo "$aur") <({ pacman -Qqem || true; } | { grep -v -- '-debug$' || true; } | sort))
missing=$(comm -23 <(printf '%s\n' "$listed" "$aur" | sort -u) <(pacman -Qq | sort))

show() { [[ -z $2 ]] || printf '%s:\n%s\n\n' "$1" "$(sed 's/^/  /' <<< "$2")"; }
append() { # file, names
  [[ -n $2 ]] || return 0
  printf '%s\n' "$(cat "$1")" "$2" | sort -u > "$1.new"
  mv "$1.new" "$1"
}

case ${1:-diff} in
  diff)
    show "Installed but not in the repo" "$extra"
    show "Installed from the AUR but not in the repo" "$extra_aur"
    show "In the repo but not installed" "$missing"
    [[ -n $extra$extra_aur$missing ]] || echo "Packages match the repo." ;;
  add)
    append packages/common.txt "$extra"
    append packages/aur.txt "$extra_aur" ;;
  prune)
    mapfile -t remove < <(printf '%s\n' "$extra" "$extra_aur" | sed '/^$/d')
    if (( ${#remove[@]} )); then sudo pacman -Rns "${remove[@]}"; else echo "Nothing to remove."; fi ;;
  *) sed -n '2,6s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
