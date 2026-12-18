#!/usr/bin/env bash
set -Eeuo pipefail
TARGET=/mnt/lexar
ROOT_DEV=/dev/nvme0n1p2
EFI_DEV=/dev/nvme0n1p1
USERNAME=ppqwqqq
HOSTNAME=arch-hyprland
SKIP_PACSTRAP=0

usage() { echo 'Usage: sudo ./install-arch-hyprland.sh [--target DIR] [--root DEV] [--efi DEV] [--user NAME] [--hostname NAME] [--skip-pacstrap]'; }
while (($#)); do
  case "$1" in
    --target) TARGET=$2; shift 2 ;;
    --root) ROOT_DEV=$2; shift 2 ;;
    --efi) EFI_DEV=$2; shift 2 ;;
    --user) USERNAME=$2; shift 2 ;;
    --hostname) HOSTNAME=$2; shift 2 ;;
    --skip-pacstrap) SKIP_PACSTRAP=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[[ $EUID -eq 0 ]] || { echo 'Run as root.' >&2; exit 1; }
command -v pacstrap >/dev/null || { echo 'pacstrap not found; use an Arch ISO/live environment.' >&2; exit 1; }
[[ -d "$TARGET" ]] || { echo "Target does not exist: $TARGET" >&2; exit 1; }
root_source=$(findmnt -no SOURCE --target "$TARGET" 2>/dev/null || true)
efi_source=$(findmnt -no SOURCE --target "$TARGET/boot" 2>/dev/null || true)
[[ "$root_source" == "$ROOT_DEV" ]] || { echo "Expected root device at target." >&2; exit 1; }
[[ "$efi_source" == "$EFI_DEV" ]] || { echo "Expected EFI device at target/boot." >&2; exit 1; }

if (( ! SKIP_PACSTRAP )); then
  pacstrap -K "$TARGET" base linux linux-firmware intel-ucode networkmanager sudo vim git base-devel zsh tmux efibootmgr pipewire pipewire-pulse wireplumber nvidia-open nvidia-utils
fi
cp -a "$TARGET/etc/fstab" "$TARGET/etc/fstab.backup" 2>/dev/null || true
genfstab -U "$TARGET" > "$TARGET/etc/fstab"

export USERNAME HOSTNAME ROOT_DEV
arch-chroot "$TARGET" /bin/bash <<'CHROOT'
set -Eeuo pipefail
ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime
hwclock --systohc
sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
sed -i 's/^#zh_CN.UTF-8 UTF-8/zh_CN.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
printf 'LANG=en_US.UTF-8\nKEYMAP=us\n' > /etc/locale.conf
printf '%s\n' "$HOSTNAME" > /etc/hostname
printf '127.0.0.1 localhost\n::1 localhost\n127.0.1.1 %s.localdomain %s\n' "$HOSTNAME" "$HOSTNAME" > /etc/hosts
pacman -S --needed --noconfirm hyprland hyprlock hypridle waybar rofi-wayland alacritty thunar sddm fcitx5 fcitx5-gtk fcitx5-qt fcitx5-chinese-addons fcitx5-configtool xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk polkit-gnome network-manager-applet blueman grim slurp wl-clipboard swaybg pavucontrol playerctl brightnessctl
id "$USERNAME" >/dev/null 2>&1 || useradd -m -G wheel,audio,video,storage,input -s /bin/zsh "$USERNAME"
echo 'Set root password:'; passwd root
echo "Set password for $USERNAME:"; passwd "$USERNAME"
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
mkdir -p /etc/modprobe.d
printf 'options nvidia_drm modeset=1 fbdev=1\n' > /etc/modprobe.d/nvidia.conf
sed -i 's/^MODULES=.*/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
mkinitcpio -P
systemctl enable NetworkManager
systemctl enable sddm
bootctl install
ROOT_UUID=$(blkid -s UUID -o value "$ROOT_DEV")
mkdir -p /boot/loader/entries
printf 'title   Arch Linux Hyprland\nlinux   /vmlinuz-linux\ninitrd  /intel-ucode.img\ninitrd  /initramfs-linux.img\noptions root=UUID=%s rw nvidia_drm.modeset=1\n' "$ROOT_UUID" > /boot/loader/entries/arch.conf
printf 'default arch.conf\ntimeout 5\nconsole-mode max\neditor no\n' > /boot/loader/loader.conf
CHROOT

test -s "$TARGET/boot/loader/entries/arch.conf"
grep -q '^options root=UUID=' "$TARGET/boot/loader/entries/arch.conf"
echo 'Installation completed. Unmount the target and reboot when ready.'
