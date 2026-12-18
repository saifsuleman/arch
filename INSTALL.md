# Installing by hand

This does what `arch-install.sh` and `install.sh` do, one step at a time.

- **New machine:** start at [Part 1](#part-1-install-arch) and work down.
- **Already running Arch:** go to [Part 2](#part-2-set-up-the-repo).
- **Something broke:** see [Roll back](#roll-back-to-a-snapshot) or
  [Rescue](#rescue-a-system-that-wont-boot).

You end up with Arch on btrfs, GRUB, snapper snapshots you can roll back to, the right
graphics driver, and Hyprland, niri and i3 to choose from at login.

## Before you start

- Back up anything you care about.
- Turn **Secure Boot off** in the firmware settings, and boot the Arch USB in **UEFI** mode.
- **Keeping Windows?** Save your BitLocker recovery key first, because changing Secure
  Boot can trigger a request for it. Turn off Fast Startup, then shrink the Windows
  partition from Windows to leave free space for Arch.

## Know your hardware

On the Arch USB, run:

    lscpu | grep Vendor
    lspci -nn | grep -Ei 'vga|3d|display'

Use the results to choose your package lists from `packages/`. You need them in step 5.

| You have                     | Lists                                                       |
| ---------------------------- | ----------------------------------------------------------- |
| Every machine                | `common`                                                    |
| AMD processor                | `amd-cpu`                                                   |
| Intel processor              | `intel-cpu`                                                 |
| AMD graphics                 | `amd-gpu`                                                   |
| Intel graphics               | `intel-gpu`                                                 |
| NVIDIA GTX 16xx, RTX or newer | `nvidia`                                                   |
| NVIDIA GTX 10xx or older     | none yet, see [Older NVIDIA cards](#older-nvidia-cards)     |
| Laptop                       | `laptop`                                                    |

With two graphics chips:

- **Laptop:** use both lists, such as `intel-gpu nvidia`.
- **Desktop with an NVIDIA card:** use only `nvidia`, unless a monitor is plugged into
  the motherboard.

Examples:

- AMD desktop with an RTX card: `common amd-cpu nvidia`
- AMD desktop with a Radeon card: `common amd-cpu amd-gpu`
- Intel laptop with Intel graphics: `common intel-cpu intel-gpu laptop`

---

# Part 1: Install Arch

Do steps 1 to 10 in one sitting, in the same terminal. Later steps use variables set in
earlier ones.

## 1. Get online and get the repo

The USB's default shell is zsh. Switch to bash so that the commands here paste cleanly:

    bash

Ethernet should just work. For wifi, replace `wlan0` with the name from the first command:

    iwctl device list
    iwctl station wlan0 connect "YOUR WIFI NAME"

Check that you're online and in UEFI mode. The second command should list some files:

    ping -c 3 archlinux.org
    ls /sys/firmware/efi

Download the repo (git isn't on the USB):

    systemctl start pacman-init.service
    pacman -Sy archlinux-keyring git
    git clone https://github.com/saifsuleman/dotfiles.git
    cd dotfiles

## 2. Choose your settings

Edit these, then paste them:

    MYHOST=mypc
    MYUSER=saifs
    MYZONE=Europe/London
    KEYMAP=us
    XKB=us
    LISTS="common amd-cpu nvidia"

`LISTS` comes from [Know your hardware](#know-your-hardware). For a UK keyboard, use
`KEYMAP=uk` and `XKB=gb`. They really are different names for the same layout.

    loadkeys "$KEYMAP"

## 3. Partition the disk

Find your disk:

    lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTTYPENAME

You need two partitions: a small EFI one and a big one for Arch. Follow **A or B**, not
both.

### A. Use the whole disk

**This erases the entire disk.** Set `DISK` to yours:

    DISK=/dev/nvme0n1

    wipefs -a "$DISK"
    sgdisk --zap-all "$DISK"
    sgdisk -n1:0:+1G -t1:ef00 -c1:EFI -n2:0:0 -t2:8300 -c2:archroot "$DISK"
    partprobe "$DISK"
    lsblk "$DISK"

Set the two partitions. On SATA disks they look like `/dev/sda1` and `/dev/sda2`:

    EFI=/dev/nvme0n1p1
    ROOT=/dev/nvme0n1p2

Format the new EFI partition:

    mkfs.fat -F32 -n EFI "$EFI"

### B. Keep Windows

Run `cfdisk /dev/nvme0n1`, create a partition in the free space, choose **Write**, then
quit. Then set:

- `EFI` to the existing "EFI System" partition
- `ROOT` to the partition you just made

For example:

    EFI=/dev/nvme0n1p1
    ROOT=/dev/nvme0n1p5

**Don't format the EFI partition.** Windows needs it to boot.

## 4. Create the btrfs layout

**This erases `$ROOT`.** Check both values first:

    lsblk -o NAME,SIZE,FSTYPE,LABEL "$EFI" "$ROOT"

Format it and create the subvolumes:

    mkfs.btrfs -f -L archroot "$ROOT"
    mount "$ROOT" /mnt
    for sv in @ @home @log @pkg @swap @snapshots; do
      btrfs subvolume create "/mnt/$sv"
    done
    umount /mnt

Mount everything where it belongs:

    OPTS=noatime,compress=zstd:3
    mount -o "$OPTS,subvol=@" "$ROOT" /mnt
    mount --mkdir -o "$OPTS,subvol=@home" "$ROOT" /mnt/home
    mount --mkdir -o "$OPTS,subvol=@log" "$ROOT" /mnt/var/log
    mount --mkdir -o "$OPTS,subvol=@pkg" "$ROOT" /mnt/var/cache/pacman/pkg
    mount --mkdir -o "$OPTS,subvol=@swap" "$ROOT" /mnt/swap
    mount --mkdir -o "$OPTS,subvol=@snapshots" "$ROOT" /mnt/.snapshots
    chmod 750 /mnt/.snapshots
    mount --mkdir -o fmask=0022,dmask=0022 "$EFI" /mnt/efi

Why it's split up:

- Only `@` is snapshotted and rolled back. Your files in `@home` and the logs in `@log`
  stay as they are.
- The kernel in `/boot` is part of `@`, so each snapshot has the kernel that matches it.
- `@snapshots` is separate, so the snapshots survive when `@` is replaced.

## 5. Install the packages

The keyboard file has to exist first, because the boot image is built during the install:

```bash
mkdir -p /mnt/etc/X11/xorg.conf.d
cat > /mnt/etc/vconsole.conf <<CONF
KEYMAP=$KEYMAP
XKBLAYOUT=$XKB
XKBMODEL=pc105+inet
XKBOPTIONS=terminate:ctrl_alt_bksp
CONF
cat > /mnt/etc/X11/xorg.conf.d/00-keyboard.conf <<CONF
Section "InputClass"
        Identifier "system-keyboard"
        MatchIsKeyboard "on"
        Option "XkbLayout" "$XKB"
        Option "XkbModel" "pc105+inet"
        Option "XkbOptions" "terminate:ctrl_alt_bksp"
EndSection
CONF
```

Put your lists together and look them over:

    PKGS=$(for list in $LISTS; do cat "packages/$list.txt"; done | sort -u)
    echo $PKGS

**GTX 10xx or older only:** use the open source driver for now:

    PKGS="$PKGS vulkan-nouveau lib32-vulkan-nouveau"

Install. This is the long one:

    pacstrap -K -C etc/pacman.conf /mnt $PKGS

## 6. Copy the system settings

This copies the repo's settings for pacman, GRUB, the boot image, language and snapper:

    cp -r etc/. /mnt/etc/
    chmod 640 /mnt/etc/snapper/configs/root

Now set the graphics modules that load at boot.

- **You used the `nvidia` list:** leave it alone. The file already loads the NVIDIA modules.
- **Anything else, including older NVIDIA cards:** remove them, because they aren't
  installed:

      sed -i 's/^MODULES=.*/MODULES=()/' /mnt/etc/mkinitcpio.conf

AMD and Intel graphics need nothing more.

## 7. Set up fstab and swap

    genfstab -U /mnt | sed -E 's/,subvolid=[0-9]+//' >> /mnt/etc/fstab

The `sed` part matters. It makes fstab find subvolumes by name only, so it still works
after a rollback replaces `@`.

Create a 16 GB swapfile, or skip this if you don't want swap:

    btrfs filesystem mkswapfile --size 16g /mnt/swap/swapfile
    echo "/swap/swapfile none swap defaults 0 0" >> /mnt/etc/fstab

Check the result. There should be six btrfs lines, `/efi`, and the swapfile:

    cat /mnt/etc/fstab

## 8. Name, time, language and user

```bash
echo "$MYHOST" > /mnt/etc/hostname
cat >> /mnt/etc/hosts <<HOSTS
127.0.0.1 localhost
::1 localhost
127.0.1.1 $MYHOST.localdomain $MYHOST
HOSTS

ln -sf "/usr/share/zoneinfo/$MYZONE" /mnt/etc/localtime
arch-chroot /mnt hwclock --systohc
arch-chroot /mnt locale-gen
```

Create your user and let it use `sudo`:

    arch-chroot /mnt useradd -m -G wheel -s /usr/bin/zsh "$MYUSER"
    echo '%wheel ALL=(ALL:ALL) ALL' > /mnt/etc/sudoers.d/10-wheel
    chmod 440 /mnt/etc/sudoers.d/10-wheel

Set a password for root, then for yourself:

    arch-chroot /mnt passwd
    arch-chroot /mnt passwd "$MYUSER"

## 9. Boot loader and services

    arch-chroot /mnt mkinitcpio -P
    arch-chroot /mnt grub-install --target=x86_64-efi --efi-directory=/efi --bootloader-id=Arch
    arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg
    arch-chroot /mnt systemctl enable $(cat packages/services.txt)

**Laptops only:**

    arch-chroot /mnt systemctl enable power-profiles-daemon.service

## 10. Dotfiles, then reboot

Copy the repo into your home folder and apply it:

    cp -a "$PWD" "/mnt/home/$MYUSER/dotfiles"
    arch-chroot /mnt chown -R "$MYUSER:$MYUSER" "/home/$MYUSER/dotfiles"
    arch-chroot /mnt runuser -l "$MYUSER" -s /bin/bash -c 'chezmoi init --source "$HOME/dotfiles" --apply'

Reboot, and remove the USB:

    cd /
    umount -R /mnt
    reboot

## 11. After the first boot

1. Pick Hyprland, niri or i3 on the login screen and log in. In all three, the repo's
   terminal is Ghostty. In Hyprland and niri, `Super+Return` opens it.
2. For wifi, run `nmtui`. The connection from the USB doesn't carry over.
3. Install the [AUR packages](#5-aur-packages).
4. [Check that snapshots work](#check-that-snapshots-work).
5. [Check the graphics driver](#check-the-graphics-driver).
6. If Windows is missing from the boot menu, run
   `sudo grub-mkconfig -o /boot/grub/grub.cfg`.

You can skip the rest of Part 2, because Part 1 already did it.

---

# Part 2: Set up the repo

For a machine that already runs Arch. Run these as your normal user, not root.

## 1. Get the repo

    sudo pacman -S --needed git
    git clone https://github.com/saifsuleman/dotfiles.git ~/dotfiles
    cd ~/dotfiles

To push changes later, switch to SSH:

    git remote set-url origin git@github.com:saifsuleman/dotfiles.git

## 2. Packages

Steam needs the `multilib` repository. In `/etc/pacman.conf`, uncomment both of these
lines:

    [multilib]
    Include = /etc/pacman.d/mirrorlist

Install the lists for [your hardware](#know-your-hardware). Change the names in the
brackets to match:

    sudo pacman -Syu --needed $(cat packages/{common,amd-cpu,nvidia}.txt)

Skip `nvidia` if you have an [older card](#older-nvidia-cards).

## 3. Dotfiles

    chezmoi init --source ~/dotfiles --apply

chezmoi asks before it replaces a file that has changed. Most files become links into the
repo, so don't move or delete `~/dotfiles` afterwards.

If it complains about `/etc/vconsole.conf`, set your keyboard layout and try again:

    sudo localectl set-keymap us

**Not me?** Change the name and email in `home/dot_gitconfig`.

For a monitor that needs a particular resolution or refresh rate, add it to
`home/.chezmoidata/machines.toml` under your hostname, then run `chezmoi apply`.

## 4. Services and shell

    sudo systemctl enable NetworkManager sddm systemd-timesyncd
    chsh -s /usr/bin/zsh

If you already use another network manager or login screen, disable it first.

**Laptops only:**

    sudo systemctl enable power-profiles-daemon

The other entries in `services.txt` are for snapshots. Enable them only if `/` is btrfs
and you boot with GRUB. See [Snapper on an existing install](#snapper-on-an-existing-install).

## 5. AUR packages

Build `yay`, then use it for the rest:

    git clone https://aur.archlinux.org/yay.git /tmp/yay
    cd /tmp/yay
    makepkg -si
    cd ~/dotfiles
    yay -S --needed $(cat packages/aur.txt)

## 6. System files

Don't copy all of `etc/` over a working system. Compare each file and take what you want:

    diff /etc/default/grub etc/default/grub
    diff /etc/mkinitcpio.conf etc/mkinitcpio.conf

- After changing `/etc/default/grub`, run `sudo grub-mkconfig -o /boot/grub/grub.cfg`.
- After changing `/etc/mkinitcpio.conf`, run `sudo mkinitcpio -P`.
- The repo's `mkinitcpio.conf` loads NVIDIA modules. Without the NVIDIA driver, use
  `MODULES=()`.

Reboot, and you're done.

---

# Graphics drivers

## Check the graphics driver

    lspci -k | grep -EA3 'VGA|3D|Display'

| Graphics | "Kernel driver in use" should be       |
| -------- | -------------------------------------- |
| AMD      | `amdgpu`                               |
| Intel    | `i915` or `xe`                         |
| NVIDIA   | `nvidia` (`nouveau` before you switch) |

## AMD

Nothing to configure. The driver is in the kernel, and `amd-gpu` adds Vulkan for games.

## Intel

Nothing to configure. For hardware video decoding on Broadwell (2014) or newer, you can
also install this, which isn't in the repo's lists:

    sudo pacman -S intel-media-driver

## NVIDIA GTX 16xx, RTX or newer

The `nvidia` list installs `nvidia-open`, which is built for the standard `linux` kernel.
The driver turns on what Wayland needs by default, so no kernel parameters are required.
This should print `Y`:

    sudo cat /sys/module/nvidia_drm/parameters/modeset

- **Other kernels:** use `nvidia-open-lts` for `linux-lts`. For any other kernel, use
  `nvidia-open-dkms` plus that kernel's headers.
- **Laptop with two graphics chips:** install `nvidia-prime`, then start a program on the
  NVIDIA chip with `prime-run`, such as `prime-run steam`.

## Older NVIDIA cards

Current drivers dropped the GTX 10xx and everything before it. If you followed Part 1,
you're on `nouveau`, the open source driver. It works, but games run slowly.

**GTX 750, 9xx and 10xx:** switch to the older 580 driver from the AUR. You need
[yay](#5-aur-packages) first.

    sudo pacman -S --needed linux-headers
    yay -S nvidia-580xx-dkms nvidia-580xx-utils lib32-nvidia-580xx-utils

Load it at boot, rebuild the boot image and restart:

    sudo sed -i 's/^MODULES=.*/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
    sudo mkinitcpio -P
    reboot

**GTX 6xx and 7xx (except the 750):** stay on `nouveau`. Their last driver, 470, is too
old for Hyprland and niri.

**Don't run `install.sh` or `arch-install.sh` on these machines as they are.** They see
an NVIDIA card and choose `nvidia-open`, which doesn't support it. On that machine, empty
`packages/nvidia.txt` first, and don't commit the change.

---

# Snapshots

Snapper takes a snapshot of `/` every hour and before and after every pacman change. Old
ones are deleted automatically. It keeps:

| Kind           | Kept                                       |
| -------------- | ------------------------------------------ |
| Timed          | 5 hourly, 7 daily, 4 weekly, 3 monthly     |
| Pacman, manual | the last 10, plus 5 marked important       |

`/home` is **not** included, so this doesn't back up your files. Snapshots are also on the
same disk, so they won't help if it dies.

## Check that snapshots work

    sudo snapper -c root create --description "first snapshot"
    sudo snapper -c root list
    systemctl status snapper-timeline.timer snapper-cleanup.timer grub-btrfsd

Your snapshot should be in the list, and all three services should be active. The next
time you boot, GRUB should have an "Arch Linux snapshots" menu.

## Everyday commands

    sudo snapper -c root list
    sudo snapper -c root status 10..11
    sudo snapper -c root undochange 10..11 /etc/pacman.conf
    sudo snapper -c root delete 10

In order, these list the snapshots, show which files changed between 10 and 11, put one
file back to how it was in 10, and delete 10. `btrfs-assistant` does the same in a window.

## Roll back to a snapshot

Don't use `snapper rollback`. It expects a different layout. Instead, you replace `@`
with a copy of a good snapshot.

**If the system still boots,** open a terminal and run `sudo -i`.

**If it doesn't,** try an entry from the snapshots menu in GRUB. Snapshots are read-only,
so the desktop may not start. If so, press `Ctrl+Alt+F3` and log in there. If that fails
too, use the Arch USB, where you're already root.

1. Find your Arch partition, and mount the top of it. Change `nvme0n1p5` to yours:

       lsblk -f
       mount --mkdir -o subvolid=5 /dev/nvme0n1p5 /mnt/top
       cd /mnt/top

2. Choose a snapshot. This shows each one's number, date and description:

       grep -E '<(date|description)>' @snapshots/*/info.xml

3. Set the old system aside and copy the snapshot into its place. Change `42` to your
   number:

       mv @ @broken
       btrfs subvolume snapshot @snapshots/42/snapshot @

4. Remove the pacman lock, which a snapshot taken during an update can contain:

       rm -f @/var/lib/pacman/db.lck

5. Check that fstab doesn't mention `subvolid`. This should print nothing:

       grep subvolid @/etc/fstab

   If it prints lines, fix them, or the system may not mount properly:

       sed -i -E 's/,subvolid=[0-9]+//' @/etc/fstab

6. Reboot as normal:

       cd /
       umount /mnt/top
       reboot

`@broken` takes up space but keeps anything you need from the old system. Once you're
happy, mount the top again as in step 1 and delete it:

    btrfs subvolume delete --recursive /mnt/top/@broken

## Snapper on an existing install

This needs `/` to be a btrfs subvolume, and no existing snapper setup. If you have neither
`/.snapshots` nor a snapper config, let snapper create both, then use the repo's limits:

    cd ~/dotfiles
    sudo snapper -c root create-config /
    sudo install -m640 etc/snapper/configs/root /etc/snapper/configs/root
    sudo systemctl enable --now snapper-timeline.timer snapper-cleanup.timer

If you boot with GRUB, also add the snapshots menu:

    sudo systemctl enable --now grub-btrfsd
    sudo grub-mkconfig -o /boot/grub/grub.cfg

This puts `.snapshots` inside your root subvolume, not in a separate `@snapshots`. The
everyday commands work the same, but **the rollback steps above don't apply as written**.
They assume the layout from Part 1.

---

# Rescue a system that won't boot

Boot the Arch USB and mount the system. Change the partitions to yours:

    bash
    ROOT=/dev/nvme0n1p5
    EFI=/dev/nvme0n1p1
    mount -o subvol=@ "$ROOT" /mnt
    mount -o subvol=@home "$ROOT" /mnt/home
    mount -o subvol=@log "$ROOT" /mnt/var/log
    mount -o subvol=@pkg "$ROOT" /mnt/var/cache/pacman/pkg
    mount "$EFI" /mnt/efi
    arch-chroot /mnt

You're now inside your installed system. Common fixes:

| Problem                                | Try                                                   |
| -------------------------------------- | ----------------------------------------------------- |
| No GRUB, or it goes straight to Windows | The `grub-install` and `grub-mkconfig` commands from [step 9](#9-boot-loader-and-services), without `arch-chroot /mnt` |
| Stops early in boot                    | `mkinitcpio -P`, and read any errors                  |
| An update was interrupted              | `pacman -Syu`, then `mkinitcpio -P`                   |
| Black screen with NVIDIA               | Check that your card matches the [right driver](#graphics-drivers) |
| Forgotten password                     | `passwd saifs`                                        |

Then leave and restart:

    exit
    umount -R /mnt
    reboot
