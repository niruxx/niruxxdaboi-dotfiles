# Arch Linux Installation Guide: LUKS/LVM with rEFInd

This guide covers a manual Arch Linux installation with disk encryption, LVM, and rEFInd, followed by first-boot checks and desktop setup. For the optional post-install Fortnite and EACv2 setup, see [POST-Fortnite-EACv2-Instructions.md](POST-Fortnite-EACv2-Instructions.md).

> **Read before proceeding**
>
> - This is an installation plan, not a tested recipe. Arch packages and firmware behavior can change; check current Arch documentation when troubleshooting.

## Target Arch layout

The installation produces this layout:

| Component | Configuration |
|---|---|
| Firmware | UEFI, Secure Boot initially off |
| EFI System Partition | 1 GiB FAT32, mounted at `/boot` |
| Encrypted partition | Remaining disk space, LUKS |
| LVM | One VG named `archlinux-vg`, one ext4 LV named `root` |
| Home | Directory on `/`, no separate LV |
| Normal boot | rEFInd and the Arch `linux` kernel |

## Before you start

- Enable **UEFI** in firmware.
- Leave Secure Boot disabled while installing. It will be enabled after keys and boot files are prepared.
- Boot the current Arch ISO in UEFI mode and connect to the internet.
- Identify the target disk with `lsblk` (lists block devices and their partitions). The examples below use `/dev/nvme0n1`; substitute your actual disk and partition names throughout.
- Identify your CPU and GPU so you can choose the matching microcode and graphics packages below.

## Manual install

These commands create the target layout from the live ISO. Substitute the disk, CPU microcode package, timezone, hostname, and username. **The partitioning commands erase `/dev/nvme0n1`.**

### 1. Prepare the live environment

```bash
ls /sys/firmware/efi/efivars >/dev/null && echo 'UEFI mode confirmed' # Check that the live ISO was booted in UEFI mode.
timedatectl set-ntp true # Enable network time synchronization.
ping -c1 archlinux.org # Check internet and DNS connectivity.
```

For Wi-Fi, use `iwctl` to open its interactive wireless prompt, then run `station <device> connect <SSID>` there to join a network.

### 2. Partition the disk

```bash
lsblk # Identify the target disk and existing partitions.
sgdisk --zap-all /dev/nvme0n1 # Erase partition table data on the target disk.
sgdisk -n1:0:+1GiB -t1:ef00 -c1:ESP /dev/nvme0n1 # Create a 1 GiB EFI System Partition.
sgdisk -n2:0:0 -t2:8309 -c2:cryptlvm /dev/nvme0n1 # Use the remaining space for the encrypted-system partition.
```

For a SATA disk such as `/dev/sda`, partition names are usually `/dev/sda1` and `/dev/sda2`; NVMe names include `p`, such as `/dev/nvme0n1p1` and `/dev/nvme0n1p2`.

### 3. Create LUKS, LVM, and filesystems

```bash
cryptsetup luksFormat /dev/nvme0n1p2 # Encrypt the second partition and set its passphrase.
cryptsetup open /dev/nvme0n1p2 cryptlvm # Unlock it as /dev/mapper/cryptlvm.
pvcreate /dev/mapper/cryptlvm # Initialize the unlocked device as an LVM physical volume.
vgcreate archlinux-vg /dev/mapper/cryptlvm # Create the LVM volume group.
lvcreate -l 100%FREE -n root archlinux-vg # Allocate all free space to the root logical volume.

mkfs.fat -F32 /dev/nvme0n1p1 # Format the EFI partition as FAT32.
mkfs.ext4 /dev/archlinux-vg/root # Format the root logical volume as ext4.
mount /dev/archlinux-vg/root /mnt # Mount the new root filesystem for installation.
mount --mkdir /dev/nvme0n1p1 /mnt/boot # Create /mnt/boot and mount the EFI partition there.
```

### 4. Install the base system

Choose the CPU microcode package and GPU packages for your hardware. AMD CPUs use `amd-ucode`; Intel CPUs use `intel-ucode`. For mixed-vendor systems, install both microcode packages. AMD GPUs use the kernel's `amdgpu` driver plus Mesa's Vulkan driver. Intel integrated GPUs use Mesa and the Intel Vulkan driver. NVIDIA package choice depends on GPU generation and is described below.

Install the matching packages with the base system. Replace `<microcode>` and `<gpu-packages>` with the values from the table; do not type the angle-bracket placeholders literally.

| Hardware | Packages to substitute |
|---|---|
| AMD CPU | `<microcode>` = `amd-ucode` |
| Intel CPU | `<microcode>` = `intel-ucode` |
| AMD Radeon GPU supported by `amdgpu` | `<gpu-packages>` = `mesa vulkan-radeon` |
| Intel integrated GPU | `<gpu-packages>` = `mesa vulkan-intel` |
| NVIDIA GPU supported by current proprietary driver | `<gpu-packages>` = `nvidia nvidia-utils` |
| NVIDIA GPU supported by current open kernel modules | `<gpu-packages>` = `nvidia-open nvidia-utils` |

AMD's `amdgpu` and `radeon` kernel drivers are included with Linux; they are selected according to GPU generation and support. Most GCN and newer Radeon GPUs use `amdgpu`, while older supported models may use `radeon` or can optionally use `amdgpu` when supported. Check the current Arch [AMDGPU](https://wiki.archlinux.org/title/AMDGPU) and [ATI](https://wiki.archlinux.org/title/ATI) pages for your exact model. `xf86-video-amdgpu` is an optional Xorg DDX driver, not the kernel driver; most Xorg setups should use the built-in `modesetting` driver and do not need it. Install `xf86-video-amdgpu` only if you need its features or are troubleshooting a specific issue.

For 32-bit games and applications, enable `[multilib]` in `/etc/pacman.conf` after installation and install `lib32-mesa` plus the matching `lib32-vulkan-radeon`, `lib32-vulkan-intel`, or `lib32-nvidia-utils` package. NVIDIA support varies by GPU generation: check the current Arch NVIDIA page and select its appropriate driver package. If using a kernel other than `linux`, choose the matching driver variant (often a DKMS package) and install kernel headers. Packages such as `nvidia` or `nvidia-open` build for Arch's current `linux` kernel; prefer the open module for supported recent GPUs. For older supported cards, use the proprietary driver package appropriate to that generation.

```bash
pacstrap -K /mnt base linux linux-firmware <microcode> <gpu-packages> \
  lvm2 cryptsetup sudo vim networkmanager refind efibootmgr \
  sbctl tpm2-tools git # Install Arch, selected hardware packages, and system tools.
genfstab -U /mnt >> /mnt/etc/fstab # Add the mounted filesystems to the new system's fstab.
arch-chroot /mnt # Enter the installed system to configure it.
```

### 5. Configure the system

Run inside the chroot; replace placeholders with your values.

```bash
ln -sf /usr/share/zoneinfo/<Region>/<City> /etc/localtime # Set the system timezone.
hwclock --systohc # Set the hardware clock from system time.
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen # Enable the English UTF-8 locale.
locale-gen # Generate the enabled locales.
echo 'LANG=en_US.UTF-8' > /etc/locale.conf # Set the default system language.
echo '<hostname>' > /etc/hostname # Set the computer's hostname.
passwd # Set the root account password.
useradd -m -G wheel <user> # Create a user with a home directory and wheel-group access.
passwd <user> # Set the new user's password.
EDITOR=vim visudo # Safely edit sudoers and uncomment the %wheel rule.
systemctl enable NetworkManager # Start network management automatically at boot.
```

### 6. Configure initramfs for LUKS and LVM

Edit `/etc/mkinitcpio.conf` and set `HOOKS` with `encrypt` before `lvm2`:

```text
HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt lvm2 filesystems fsck)
```

Then rebuild initramfs:

```bash
mkinitcpio -P # Rebuild all initramfs images with the configured encryption and LVM hooks.
```

This uses the `encrypt` and `cryptdevice=` style. If you choose systemd-based initramfs hooks instead, use `sd-encrypt` and its matching `rd.luks.name=` option; do not mix the two styles.

### 7. Install and configure rEFInd

```bash
refind-install # Install rEFInd to the EFI System Partition and register its boot entry.
```

`refind-install` may copy kernel options from the live ISO, which are not suitable for the installed system. Write the installed system's LUKS and root options explicitly:

```bash
LUKS_UUID="$(blkid -s UUID -o value /dev/nvme0n1p2)" # Read the UUID of the encrypted partition.
cat > /boot/refind_linux.conf <<EOF # Write the kernel options rEFInd needs to unlock and mount root.
"Boot Arch" "cryptdevice=UUID=${LUKS_UUID}:cryptlvm root=/dev/mapper/archlinux--vg-root rw"
EOF
cat /boot/refind_linux.conf # Display the file so you can confirm the saved options.
```

Confirm the UUID is for the LUKS partition and the root path matches the VG. The doubled hyphen in `/dev/mapper/archlinux--vg-root` represents the VG name's hyphen.

### 8. Finish

```bash
exit # Leave the installed-system chroot.
umount -R /mnt # Unmount the installed system's filesystems.
reboot # Restart and boot the new Arch installation.
```

Continue with [First boot and check rEFInd](#first-boot-and-check-refind), then install a desktop environment and configure its services.

## First boot and check rEFInd

Boot Arch through rEFInd. Confirm it asks for the LUKS passphrase and reaches the installed system. If it fails, boot the live ISO, mount root and ESP, and correct `/boot/refind_linux.conf`. Each entry uses the form `"Label" "kernel options..."`; the LUKS and root options must match the installed layout.

Confirm root and VG after login:

```bash
findmnt / # Show which filesystem is mounted as root.
sudo vgs # Confirm the expected LVM volume group is active.
```

## Install a desktop environment and enable services

Run these steps after the first successful boot. Pick a desktop environment and its display manager. Enable only the display manager you installed. The package groups and display managers below are examples; review each environment's ArchWiki installation page for optional components.

### Create standard user directories

Install `xdg-user-dirs`, then run its update command as your regular user (not with `sudo`) after logging into the desktop. It creates standard folders such as `~/Documents`, `~/Downloads`, `~/Music`, `~/Pictures`, and `~/Videos`:

```bash
sudo pacman -S xdg-user-dirs # Install the tool that manages standard user folders.
xdg-user-dirs-update # Create or update the folders for the current user.
```

To use localized folder names, set `LANG` in your locale configuration before running `xdg-user-dirs-update`. The command records the folder paths in `~/.config/user-dirs.dirs`; edit that file if you want different names or locations.

### Install a desktop environment

Choose one desktop environment, or install only a window manager if you prefer a minimal setup:

| Desktop | Example install command | Display manager options |
|---|---|---|
| KDE Plasma | `sudo pacman -S plasma kde-applications # Install Plasma and KDE applications` | `sddm` |
| GNOME | `sudo pacman -S gnome # Install the GNOME desktop group` | `gdm` |
| Xfce | `sudo pacman -S xfce4 xfce4-goodies # Install Xfce and its extra tools` | `lightdm lightdm-gtk-greeter` |

For Xfce, install and configure LightDM's greeter before enabling it. Other desktops and window managers can use a different display manager or start from a TTY. Install the desktop packages, then enable the corresponding display manager at boot:

```bash
sudo systemctl enable sddm # Enable SDDM at boot for KDE Plasma.
# For GNOME, use this instead:
sudo systemctl enable gdm # Enable GDM at boot for GNOME.
# For Xfce after configuring its greeter, use this instead:
sudo systemctl enable lightdm # Enable LightDM at boot for Xfce.
```

Do not enable more than one display manager. Reboot or run `sudo systemctl start <display-manager> # Start the chosen display manager now` to test.

### Configure PipeWire audio

Install PipeWire, its PulseAudio and ALSA compatibility layers, and WirePlumber (the session manager):

```bash
sudo pacman -S pipewire-audio pipewire-pulse pipewire-alsa wireplumber # Install PipeWire, compatibility layers, and its session manager.
```

PipeWire's user services are socket-activated when the user logs in; no system-wide service enable is needed. Log out and back in (or reboot), then check audio in the desktop's sound settings. Do not run PulseAudio alongside `pipewire-pulse`.

### Enable NetworkManager, Bluetooth, and printing

NetworkManager was installed with the base system. Enable these system services:

```bash
sudo pacman -S bluez bluez-utils cups # Install Bluetooth tools and the printing service.
sudo systemctl enable --now NetworkManager.service # Enable and start networking now.
sudo systemctl enable --now bluetooth.service # Enable and start Bluetooth now.
sudo systemctl enable --now cups.service # Enable and start printing now.
```

Use the desktop's network and Bluetooth settings, or `nmcli` and `bluetoothctl`. CUPS provides the printing service; add printer drivers as needed and open `http://localhost:631` to configure printers. Some printers require a vendor or model-specific driver package.

## Optional Fortnite and EACv2 setup

After completing the Arch installation and desktop setup, follow [POST-Fortnite-EACv2-Instructions.md](POST-Fortnite-EACv2-Instructions.md) for the optional Epic Games Launcher, Fortnite, and EACv2 configuration.
