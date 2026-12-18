#!/usr/bin/env bash
# Snapshot package lists, /etc copies and noctalia settings, then commit and push.
# Usage: ./save.sh ["commit message"]      ./save.sh --no-commit  (refresh files only)
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

# Explicitly installed packages only; dependencies come back by themselves
pacman -Qqen > packages/pacman.txt
{ pacman -Qqem || true; } | { grep -v -- '-debug$' || true; } > packages/aur.txt

# Reference copies of changed system files
for f in /etc/pacman.conf /etc/default/grub /etc/mkinitcpio.conf \
         /etc/X11/xorg.conf.d/00-keyboard.conf; do
  [[ -r $f ]] && install -Dm644 "$f" ".$f"
done

# Noctalia rewrites this file itself, so it's copied instead of symlinked
noctalia="$HOME/.local/state/noctalia/settings.toml"
[[ -r $noctalia ]] && install -Dm644 "$noctalia" state/noctalia/settings.toml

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
