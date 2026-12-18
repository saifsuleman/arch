# dotfiles

Arch setup: configs symlinked with GNU Stow, plus package lists.

- `home/` mirrors `~` and is symlinked into place
- `packages/` explicitly installed packages (`pacman.txt`, `aur.txt`)
- `etc/` reference copies of system files, never applied automatically
- `state/` settings that get copied instead of symlinked

## Everyday use

Edit configs as normal, then run `./save.sh "message"`.

To add a config:

    mv ~/.config/foo ~/dotfiles/home/.config/
    stow --dir ~/dotfiles --target ~ home

## New machine

    git clone <repo> ~/dotfiles && ~/dotfiles/install.sh

Check `packages/pacman.txt` first on different hardware (nvidia, amd-ucode).
