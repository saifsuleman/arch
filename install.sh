#!/usr/bin/env bash
# Bring a running Arch system in line with this repo, as your normal user.
# Safe to run again.   ./install.sh --configs-only  skips packages and services.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

[[ $EUID -ne 0 ]] || { echo "Run this as your user, not root."; exit 1; }

# chezmoi asks before replacing a file that has changed
link_configs() { chezmoi init --source "$PWD" --apply; }

if [[ ${1:-} == --configs-only ]]; then
  link_configs
  exit 0
fi

if ! grep -qx multilib <<< "$(pacman-conf --repo-list)"; then
  echo "Enable [multilib] in /etc/pacman.conf first (steam needs it)."; exit 1
fi

mapfile -t pkgs < <(./pkgs.sh list)
sudo pacman -Syu --needed "${pkgs[@]}"
link_configs

mapfile -t services < packages/services.txt
if grep -qx laptop <<< "$(./hardware.sh)"; then services+=(power-profiles-daemon.service); fi
sudo systemctl enable "${services[@]}"
[[ $SHELL == */zsh ]] || chsh -s /usr/bin/zsh

if ! command -v yay >/dev/null; then
  tmp=$(mktemp -d)
  git clone https://aur.archlinux.org/yay.git "$tmp/yay"
  (cd "$tmp/yay" && makepkg -si)
fi
mapfile -t aur < packages/aur.txt
(( ${#aur[@]} == 0 )) || yay -S --needed "${aur[@]}"

echo "Done. Reboot if this is a new machine."
