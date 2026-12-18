#!/usr/bin/env bash
# Set up a fresh Arch install from this repo. Run as your normal user.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

[[ $EUID -ne 0 ]] || { echo "Run this as your user, not root."; exit 1; }
if ! pacman-conf --repo-list | grep -qx multilib; then
  echo "Enable [multilib] in /etc/pacman.conf first (steam needs it)."; exit 1
fi

# Packages
sudo pacman -Syu --needed git base-devel stow
sudo pacman -S --needed - < packages/pacman.txt
if ! command -v yay >/dev/null; then
  tmp=$(mktemp -d)
  git clone https://aur.archlinux.org/yay.git "$tmp/yay"
  (cd "$tmp/yay" && makepkg -si)
fi
mapfile -t aur < packages/aur.txt
(( ${#aur[@]} == 0 )) || yay -S --needed "${aur[@]}"

# Configs. ~/.config must be a real directory, or stow links the whole thing
# into the repo. Stow stops without changing anything if a real file is in the way.
mkdir -p "$HOME/.config"
stow --dir=. --target="$HOME" home

noctalia="$HOME/.local/state/noctalia/settings.toml"
[[ -e $noctalia ]] || install -Dm644 state/noctalia/settings.toml "$noctalia"

# Services and shell
sudo systemctl enable NetworkManager sddm grub-btrfsd \
  snapper-cleanup.timer snapper-timeline.timer
[[ $SHELL == */zsh ]] || chsh -s /usr/bin/zsh

echo "Done. Compare etc/ with /etc by hand, set up snapper, then reboot."
