#!/usr/bin/env bash
# Record new packages and /etc changes, then commit and push.
# Usage: ./save.sh ["commit message"]      ./save.sh --no-commit  (refresh files only)
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

# Only adds. To drop a package everywhere, delete it from packages/ by hand.
./pkgs.sh add

# System files that arch-install.sh puts back. To track another, copy it into etc/ once.
hardware=$(./hardware.sh)
while IFS= read -r -d '' f; do
  # This one names the NVIDIA modules, so only save it from an NVIDIA machine
  [[ $f == mkinitcpio.conf && $hardware != *nvidia* ]] && continue
  [[ -r /etc/$f ]] && install -Dm644 "/etc/$f" "etc/$f"
done < <(cd etc && find . -type f -printf '%P\0')

# Only root can read this one, so only ask for sudo when it has changed
snapper=/etc/snapper/configs/root
if [[ -e $snapper && ( ! -e .$snapper || $snapper -nt .$snapper ) ]]; then
  mkdir -p "$(dirname ".$snapper")"
  if content=$(sudo cat "$snapper"); then
    printf '%s\n' "$content" > ".$snapper"
  else
    echo "warning: $snapper not saved (needs sudo)"
  fi
fi

[[ ${1:-} == --no-commit ]] && exit 0

git add -A
if git diff --cached --quiet; then
  echo "Nothing new to commit."
else
  git status --short
  git commit -m "${1:-update $(date +%F)}"
fi

if git remote get-url origin >/dev/null 2>&1; then
  git push -u origin HEAD
else
  echo "No 'origin' remote yet, so nothing was pushed."
fi
