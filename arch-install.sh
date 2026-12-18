#!/usr/bin/env bash
# Install Arch from the live ISO, set up like the machine this repo came from.
# Run as root. Nothing is touched until you confirm. See README.md.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage:
  arch-install.sh --hostname NAME --root /dev/PART --efi /dev/PART   dual boot
  arch-install.sh --hostname NAME --disk /dev/DISK                   whole disk

  --root PART       partition to ERASE and install Arch on
  --efi PART        existing EFI partition, kept as it is (shared with Windows)
  --disk DISK       ERASE the whole disk and partition it

  --hostname NAME   required. Picks the settings in home/.chezmoidata/machines.toml
  --user NAME       default: saifs
  --keyboard us|gb  default: us
  --timezone ZONE   default: Europe/London
  --swap SIZE       swapfile size, default: 16g (0 for none)
USAGE
}
die() { echo "error: $*" >&2; exit 1; }
step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

root="" efi="" disk=""
user=saifs hostname="" keyboard=us timezone=Europe/London swap=16g
while (( $# )); do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --root|--efi|--disk|--user|--hostname|--keyboard|--timezone|--swap)
      (( $# >= 2 )) || die "$1 needs a value"
      declare "${1#--}=$2"; shift 2 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
done

repo=$(dirname "$(readlink -f "$0")")
mnt=/mnt

# ---------------------------------------------------------------- checks
[[ $EUID -eq 0 ]] || die "run this as root, from the Arch ISO"
[[ -e /run/archiso ]] || die "this only runs from the Arch live ISO"
[[ -d /sys/firmware/efi ]] || die "not booted in UEFI mode"
[[ $user =~ ^[a-z_][a-z0-9_-]*$ ]] || die "bad user name: $user"
[[ -n $hostname ]] || { usage >&2; die "give this machine a name with --hostname"; }
[[ $hostname =~ ^[a-zA-Z0-9-]+$ ]] || die "bad hostname: $hostname"
[[ $swap =~ ^(0|[0-9]+[mMgG])$ ]] || die "bad swap size: $swap"
case $keyboard in
  us) keymap=us ;;
  gb) keymap=uk ;; # the console has its own name for it
  *) die "--keyboard must be us or gb" ;;
esac
[[ -f /usr/share/zoneinfo/$timezone ]] || die "unknown timezone: $timezone"
! mountpoint -q "$mnt" || die "$mnt is in use. To retry after a failure: umount -R $mnt"
curl -fsS --retry 3 -o /dev/null https://archlinux.org || die "no network (wifi: run iwctl)"

not_in_use() {
  local mounts
  mounts=$(lsblk -nro MOUNTPOINTS "$1") || die "can't read $1"
  [[ -z ${mounts//[[:space:]]/} ]] || die "$1 is mounted or in use as swap"
}

if [[ -n $disk ]]; then
  [[ -z $root && -z $efi ]] || die "use either --disk, or --root with --efi"
  disk=$(readlink -f "$disk")
  [[ $(lsblk -dnro TYPE "$disk" 2>/dev/null) =~ ^(disk|loop)$ ]] || die "not a disk: $disk"
  not_in_use "$disk"
  target=$disk
else
  [[ -n $root && -n $efi ]] || { usage >&2; die "give --root and --efi, or --disk"; }
  root=$(readlink -f "$root") efi=$(readlink -f "$efi")
  [[ $(lsblk -dnro TYPE "$root" 2>/dev/null) == part ]] || die "not a partition: $root"
  [[ $(lsblk -dnro TYPE "$efi" 2>/dev/null) == part ]] || die "not a partition: $efi"
  [[ $root != "$efi" ]] || die "--root and --efi are the same partition"
  [[ $(blkid -p -s TYPE -o value "$efi") == vfat ]] \
    || die "$efi isn't FAT. If it's a new EFI partition: mkfs.fat -F32 $efi"
  not_in_use "$root"; not_in_use "$efi"
  target=$root
fi

hardware=$("$repo/hardware.sh")
[[ -f $repo/etc/snapper/configs/root ]] \
  || echo "note: no saved snapper config, so snapper's default limits will be used"

# --------------------------------------------------------------- confirm
echo
lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTTYPENAME,MOUNTPOINTS
cat <<INFO

  ERASE       $target
  EFI         ${efi:-new partition on $disk}
  user        $user
  hostname    $hostname
  keyboard    $keyboard
  timezone    $timezone
  swap        $swap
  packages    ${hardware//$'\n'/ }

Everything on $target will be permanently lost.
INFO
read -rp "Type $target to continue: " answer
[[ $answer == "$target" ]] || die "cancelled, nothing was changed"

# So the password is typed with the same layout as after the install
loadkeys "$keymap"
while :; do
  read -rsp "Password for $user and root: " password; echo
  read -rsp "Again: " again; echo
  [[ -n $password && $password == "$again" ]] && break
  echo "Empty or didn't match, try again."
done

trap 'echo; echo "Failed on line $LINENO. To start again: umount -R $mnt" >&2' ERR

# ----------------------------------------------------------------- disk
if [[ -n $disk ]]; then
  step "Partitioning $disk"
  wipefs -a "$disk"
  sgdisk --zap-all "$disk"
  sgdisk -n1:0:+1G -t1:ef00 -c1:EFI -n2:0:0 -t2:8300 -c2:archroot "$disk"
  partprobe "$disk"; udevadm settle
  mapfile -t parts < <(lsblk -nrpo NAME,TYPE "$disk" | awk '$2 == "part" {print $1}')
  efi=${parts[0]} root=${parts[1]}
  mkfs.fat -F32 -n EFI "$efi"
fi

step "Creating btrfs subvolumes on $root"
mkfs.btrfs -f -L archroot "$root"
mount "$root" "$mnt"
for sv in @ @home @log @pkg @swap @snapshots; do
  btrfs subvolume create "$mnt/$sv"
done
umount "$mnt"

opts=noatime,compress=zstd:3
mount -o "$opts,subvol=@" "$root" "$mnt"
mount --mkdir -o "$opts,subvol=@home" "$root" "$mnt/home"
mount --mkdir -o "$opts,subvol=@log" "$root" "$mnt/var/log"
mount --mkdir -o "$opts,subvol=@pkg" "$root" "$mnt/var/cache/pacman/pkg"
mount --mkdir -o "$opts,subvol=@swap" "$root" "$mnt/swap"
mount --mkdir -o "$opts,subvol=@snapshots" "$root" "$mnt/.snapshots"
chmod 750 "$mnt/.snapshots"
mount --mkdir -o fmask=0022,dmask=0022 "$efi" "$mnt/efi"

# ------------------------------------------------------------- packages
step "Installing packages"
systemctl start pacman-init.service
pacman -Sy --noconfirm --needed archlinux-keyring
# mkinitcpio runs during the install and wants this one to exist already
mkdir -p "$mnt/etc/X11/xorg.conf.d"
cat > "$mnt/etc/vconsole.conf" <<CONF
KEYMAP=$keymap
XKBLAYOUT=$keyboard
XKBMODEL=pc105+inet
XKBOPTIONS=terminate:ctrl_alt_bksp
CONF
cat > "$mnt/etc/X11/xorg.conf.d/00-keyboard.conf" <<CONF
Section "InputClass"
        Identifier "system-keyboard"
        MatchIsKeyboard "on"
        Option "XkbLayout" "$keyboard"
        Option "XkbModel" "pc105+inet"
        Option "XkbOptions" "terminate:ctrl_alt_bksp"
EndSection
CONF
mapfile -t pkgs < <("$repo/pkgs.sh" list)
pacstrap -K -C "$repo/etc/pacman.conf" "$mnt" "${pkgs[@]}"

# --------------------------------------------------------------- system
step "Configuring the system"
(cd "$repo/etc" && find . -type f -exec install -Dm644 {} "$mnt/etc/{}" \;)
if [[ ! -f $repo/etc/snapper/configs/root ]]; then
  install -Dm640 "$mnt/usr/share/snapper/config-templates/default" "$mnt/etc/snapper/configs/root"
fi
if ! grep -qx nvidia <<< "$hardware"; then
  sed -i 's/^MODULES=.*/MODULES=()/' "$mnt/etc/mkinitcpio.conf"
fi
chmod 640 "$mnt/etc/snapper/configs/root"

# Without subvolid, a rollback that replaces @ doesn't leave fstab pointing at the old one
genfstab -U "$mnt" | sed -E 's/,subvolid=[0-9]+//' >> "$mnt/etc/fstab"
if [[ $swap != 0 ]]; then
  btrfs filesystem mkswapfile --size "$swap" "$mnt/swap/swapfile"
  echo "/swap/swapfile none swap defaults 0 0" >> "$mnt/etc/fstab"
fi

echo "$hostname" > "$mnt/etc/hostname"
cat >> "$mnt/etc/hosts" <<HOSTS
127.0.0.1	localhost
::1	localhost
127.0.1.1	$hostname.localdomain $hostname
HOSTS
ln -sf "/usr/share/zoneinfo/$timezone" "$mnt/etc/localtime"
arch-chroot "$mnt" hwclock --systohc || echo "warning: couldn't set the hardware clock"
arch-chroot "$mnt" locale-gen

step "Creating $user"
arch-chroot "$mnt" useradd -m -G wheel -s /usr/bin/zsh "$user"
printf '%s:%s\n' "$user" "$password" root "$password" | arch-chroot "$mnt" chpasswd
echo '%wheel ALL=(ALL:ALL) ALL' > "$mnt/etc/sudoers.d/10-wheel"
chmod 440 "$mnt/etc/sudoers.d/10-wheel"

step "Boot loader and services"
arch-chroot "$mnt" mkinitcpio -P
arch-chroot "$mnt" grub-install --target=x86_64-efi --efi-directory=/efi --bootloader-id=Arch
arch-chroot "$mnt" grub-mkconfig -o /boot/grub/grub.cfg
mapfile -t services < "$repo/packages/services.txt"
if grep -qx laptop <<< "$hardware"; then services+=(power-profiles-daemon.service); fi
arch-chroot "$mnt" systemctl enable "${services[@]}"

step "Dotfiles"
cp -a "$repo" "$mnt/home/$user/dotfiles"
arch-chroot "$mnt" chown -R "$user:$user" "/home/$user/dotfiles"
arch-chroot "$mnt" runuser -l "$user" -s /bin/bash -c "/home/$user/dotfiles/install.sh --configs-only"

trap - ERR
cat <<DONE

Installed. Next:
  umount -R $mnt && reboot
Then log in as $user and run ~/dotfiles/install.sh for the AUR packages.
DONE
