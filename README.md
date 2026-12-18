# dotfiles

My Arch setup: configs, package lists, and an installer that rebuilds the
machine from the live ISO.

- `arch-install.sh` installs Arch from the live ISO
- [`INSTALL.md`](INSTALL.md) explains how to do it all by hand, without the scripts
- `install.sh` brings a running system in line with the repo
- `save.sh` records new packages and `/etc` changes, then commits and pushes
- `pkgs.sh` compares installed packages with the lists
- `home/` dotfiles, managed by [chezmoi](https://chezmoi.io)
- `packages/` package lists, and services to enable
- `etc/` mirrors `/etc`, and is put in place by `arch-install.sh`
- `wallpapers/` is linked to `~/wallpapers`

## Everyday use

Most configs in `~` are links into `home/`, so edit them as normal and the change is
live. Then run `./save.sh "message"`. It asks for sudo when the snapper config has
changed, because only root can read that file.

    chezmoi add ~/.config/foo            # start tracking a config
    chezmoi update                       # on another machine: pull and apply
    chezmoi diff                         # what `chezmoi apply` would change
    chezmoi edit --apply ~/.config/...   # edit a template

In `home/`, `dot_` stands for a leading dot. `.tmpl` files are templates: chezmoi
generates the real file, so edit the template. `create_` files are only written if
they don't exist yet, because apps change them.

Noctalia reads `~/.config/noctalia/config.toml`. The settings window saves to
`~/.local/state/noctalia/settings.toml`, which overrides it and isn't tracked. To keep
a change made there, copy it into the template.

## Keyboard layout

Hyprland, niri and the login screen follow the system layout, which isn't tracked
because it differs per machine. To change it, for example to UK:

    sudo localectl set-keymap uk
    sudo localectl set-x11-keymap gb pc105+inet "" terminate:ctrl_alt_bksp
    chezmoi apply

## Packages

    ./pkgs.sh         # compare this machine with the lists
    ./pkgs.sh add     # add unlisted packages (save.sh does this)
    ./pkgs.sh prune   # uninstall unlisted packages

`common.txt` and `aur.txt` are for every machine. `hardware.sh` picks the others, such
as `nvidia.txt` or `laptop.txt`.

`save.sh` can't tell what a package is for, so anything unlisted goes in `common.txt`
(or `aur.txt`). For a hardware-only package, add it to the right list before saving, or
move the line later.

To drop a package everywhere, delete its line, then run `./pkgs.sh prune` on each
machine. New services go in `services.txt` by hand.

To track another system file, copy it into `etc/` at the same path once, and
`save.sh` keeps it current.

## New machine

1. Back up anything you need. This repo doesn't include your personal files.
2. Pick a hostname. For monitors that need more than their preferred mode, add them to
   `home/.chezmoidata/machines.toml`. This can also wait until after the install.
3. Boot the Arch ISO in UEFI mode with Secure Boot off. For wifi, run `iwctl`.
4. Get the repo, from GitHub or a USB stick:

       git clone <repo> dotfiles && cd dotfiles

5. Run the installer. It shows the disks and asks before it erases anything.

   Next to Windows, make a partition with `cfdisk` first. Only `--root` is erased:

       lsblk -f
       ./arch-install.sh --hostname NAME --root /dev/nvme0n1p5 --efi /dev/nvme0n1p1

   Or erase a whole disk:

       ./arch-install.sh --hostname NAME --disk /dev/nvme0n1

6. Reboot, log in, connect to the network, and run `~/dotfiles/install.sh` for the
   AUR packages.

Add `--keyboard gb` for a UK layout; the default is `us`. `--help` lists the other
options.

On a machine that already runs Arch, clone the repo to `~/dotfiles` and run `install.sh`.

## Disk layout

One btrfs partition, with zstd compression. `/boot` is inside `@`, so a snapshot
includes its matching kernel.

| Subvolume    | Mounted at              |
| ------------ | ----------------------- |
| `@`          | `/`                     |
| `@home`      | `/home`                 |
| `@log`       | `/var/log`              |
| `@pkg`       | `/var/cache/pacman/pkg` |
| `@swap`      | `/swap`                 |
| `@snapshots` | `/.snapshots`           |

Snapper snapshots `/` hourly and around every pacman transaction (`snap-pac`), and
`grub-btrfs` lists the snapshots in the boot menu. `/home` isn't snapshotted.
