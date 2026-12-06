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
- Identify the target disk with `lsblk` (lists block devices and their partitions). The examples below use `/dev/nvme1n1` only as a placeholder example; Linux device numbers depend on hardware detection order, so your target may instead be `/dev/nvme0n1`, `/dev/sda`, or another device. Substitute the disk and partition names you verified throughout.
- Identify your CPU and GPU so you can choose the matching microcode and graphics packages below.

## Manual install

These commands create the target layout from the live ISO. Substitute the disk, CPU microcode package, timezone, hostname, and username. In the examples, `/dev/nvme1n1` is the whole NVMe drive, `/dev/nvme1n1p1` is its first partition, and `/dev/nvme1n1p2` is its second partition. **The partitioning commands erase `/dev/nvme1n1`; verify the disk before running them.**

### 1. Prepare the live environment

**Confirm the live ISO was booted in UEFI mode:**

```bash
ls /sys/firmware/efi/efivars >/dev/null && echo 'UEFI mode confirmed'
```

**Enable network time synchronization:**

```bash
timedatectl set-ntp true
```

**Check internet and DNS connectivity:**

```bash
ping -c1 archlinux.org
```

For Wi-Fi, use `iwctl` to open its interactive wireless prompt, then run `station <device> connect <SSID>` there to join a network.

### 2. Partition the disk

**Compare attached drives by name, size, filesystem, mount point, model, and serial number:**

```bash
lsblk -o NAME,PATH,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL
```

**Check existing filesystem labels and UUIDs before choosing a target:**

```bash
lsblk -f
```

**Inspect the selected drive's current partition table before making changes:**

```bash
sgdisk --print /dev/nvme1n1
```

**Erase partition-table metadata on the selected whole drive. This destroys its existing partition layout:**

```bash
sgdisk --zap-all /dev/nvme1n1
```

**Create GPT partition 1, a 1 GiB EFI System Partition:**

```bash
sgdisk -n1:0:+1GiB -t1:ef00 -c1:ESP /dev/nvme1n1
```

**Create GPT partition 2 in the remaining space for the LUKS container:**

```bash
sgdisk -n2:0:0 -t2:8309 -c2:cryptlvm /dev/nvme1n1
```

**Verify the new partition sizes, types, and labels:**

```bash
sgdisk --print /dev/nvme1n1
```

**Confirm the new partitions belong to the intended drive:**

```bash
lsblk -o NAME,PATH,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL /dev/nvme1n1
```

`/dev/nvme1n1` is an example device name, not a recommendation to choose the second NVMe drive. The number can change with detection order or hardware changes. Use the `MODEL`, `SERIAL`, and `SIZE` columns above to identify the actual target, and check its mount points and existing data before proceeding. If there are several similar drives, compare their serial numbers with the drive labels or firmware information. Never infer the target solely from `nvme0` or `nvme1`.

The commands create a GPT partition table with two partitions. Partition 1 (`p1`) is the 1 GiB EFI System Partition, with GPT type `ef00`, label `ESP`, and a FAT32 filesystem created in the next step. Partition 2 (`p2`) takes the remaining disk space, with GPT type `8309` for a Linux LUKS partition and label `cryptlvm`; it is encrypted and holds LVM and the root filesystem. The `sgdisk` commands create partition entries and labels, but do not create filesystems or encrypt data. Those happen in step 3.

For NVMe, partition names add `p` before the partition number: the whole drive `/dev/nvme1n1` has `/dev/nvme1n1p1` and `/dev/nvme1n1p2`. SATA examples such as `/dev/sda` usually use `/dev/sda1` and `/dev/sda2`; other device types may use other naming patterns. Replace the whole-drive name in the `sgdisk` commands, and replace the partition names in every later command. Do not append a partition number to a name without checking the actual names shown by `lsblk`.

### 3. Create LUKS, LVM, and filesystems

**Encrypt partition 2 and set its LUKS passphrase:**

```bash
cryptsetup luksFormat /dev/nvme1n1p2
```

**Unlock the encrypted partition as `/dev/mapper/cryptlvm`:**

```bash
cryptsetup open /dev/nvme1n1p2 cryptlvm
```

**Initialize the unlocked device as an LVM physical volume:**

```bash
pvcreate /dev/mapper/cryptlvm
```

**Create the LVM volume group:**

```bash
vgcreate archlinux-vg /dev/mapper/cryptlvm
```

**Allocate all free space to the root logical volume:**

```bash
lvcreate -l 100%FREE -n root archlinux-vg
```

**Format the EFI partition as FAT32:**

```bash
mkfs.fat -F32 /dev/nvme1n1p1
```

**Format the root logical volume as ext4:**

```bash
mkfs.ext4 /dev/archlinux-vg/root
```

**Mount the root filesystem for installation:**

```bash
mount /dev/archlinux-vg/root /mnt
```

**Create `/mnt/boot` and mount the EFI partition there:**

```bash
mount --mkdir /dev/nvme1n1p1 /mnt/boot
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

**Install Arch, the selected hardware packages, and system tools:**

```bash
pacstrap -K /mnt base linux linux-firmware <microcode> <gpu-packages> \
  lvm2 cryptsetup sudo nano vim networkmanager refind efibootmgr \
  sbctl tpm2-tools git pipewire-audio pipewire-pulse pipewire-alsa \
  wireplumber cups flatpak
```

**Generate the filesystem table for the installed system:**

```bash
genfstab -U /mnt >> /mnt/etc/fstab
```

**Enter the installed system to configure it:**

```bash
arch-chroot /mnt
```

### 5. Configure the system

Run inside the chroot; replace placeholders with your values.

Set the timezone:

```bash
ln -sf /usr/share/zoneinfo/<Region>/<City> /etc/localtime
```

Set the hardware clock from system time:

```bash
hwclock --systohc
```

Enable the English UTF-8 locale, then generate it:

```bash
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
```

Set the default system language and hostname:

```bash
echo 'LANG=en_US.UTF-8' > /etc/locale.conf
echo '<hostname>' > /etc/hostname
```

Set the root password:

```bash
passwd
```

Create a user with a home directory and `wheel` group membership, then set its password:

```bash
useradd -m -G wheel <user>
passwd <user>
```

Safely edit `/etc/sudoers` with `visudo`. Uncomment the `%wheel ALL=(ALL:ALL) ALL` line to allow members of `wheel` to run commands with `sudo`. If that rule is absent, add it as a new line; do not edit the file with a regular editor because `visudo` checks the syntax before saving. The user created above is already in `wheel`.

```bash
EDITOR=nano visudo
```

Alternatively, use `EDITOR=vim visudo`. Save and exit, then verify sudo access after leaving the chroot by logging in as the new user and running `sudo -v`.

Enable NetworkManager at boot:

```bash
systemctl enable NetworkManager
```

### 6. Configure initramfs for LUKS and LVM

This is the guide's **LVM on LUKS** layout: the disk partition is encrypted with LUKS, and LVM (the `archlinux-vg` volume group and `root` logical volume) lives inside the unlocked mapping. Keep the `cryptsetup` and LVM setup in step 3, this initramfs configuration, and the matching `cryptdevice=` and root options in rEFInd in sync.

Edit `/etc/mkinitcpio.conf` and set `HOOKS` with `encrypt` before `lvm2`:

```text
HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt lvm2 filesystems fsck)
```

Then rebuild initramfs:

Rebuild all initramfs images with the configured encryption and LVM hooks:

```bash
mkinitcpio -P
```

This uses the `encrypt` and `cryptdevice=` style. If you choose systemd-based initramfs hooks instead, use `sd-encrypt` and its matching `rd.luks.name=` option; do not mix the two styles.

### 7. Install and configure rEFInd

Install rEFInd to the EFI System Partition and register its boot entry:

```bash
refind-install
```

`refind-install` may copy kernel options from the live ISO, which are not suitable for the installed system. Write the installed system's LUKS and root options explicitly:

Read the UUID of the encrypted partition and write the kernel options rEFInd needs to unlock and mount root:

```bash
LUKS_UUID="$(blkid -s UUID -o value /dev/nvme1n1p2)"
cat > /boot/refind_linux.conf <<EOF
"Boot Arch" "cryptdevice=UUID=${LUKS_UUID}:cryptlvm root=/dev/mapper/archlinux--vg-root rw"
EOF
cat /boot/refind_linux.conf
```

The final command displays the file so you can confirm the saved options.

Confirm the UUID is for the LUKS partition and the root path matches the VG. The doubled hyphen in `/dev/mapper/archlinux--vg-root` represents the VG name's hyphen.

### 8. Finish

Leave the installed-system chroot:

```bash
exit
```

Unmount the installed system's filesystems:

```bash
umount -R /mnt
```

Restart and boot the new Arch installation:

```bash
reboot
```

Continue with [First boot and check rEFInd](#first-boot-and-check-refind), then install a desktop environment and configure its services.

## First boot and check rEFInd

Boot Arch through rEFInd. Confirm it asks for the LUKS passphrase and reaches the installed system. If it fails, boot the live ISO, mount root and ESP, and correct `/boot/refind_linux.conf`. Each entry uses the form `"Label" "kernel options..."`; the LUKS and root options must match the installed layout.

Confirm root and VG after login:

Show which filesystem is mounted as root:

```bash
findmnt /
```

Confirm the expected LVM volume group is active:

```bash
sudo vgs
```

## Install a desktop environment and enable services

Run these steps after the first successful boot. Pick a desktop environment and its display manager. Enable only the display manager you installed. The package groups and display managers below are examples; review each environment's ArchWiki installation page for optional components.

### Create standard user directories

Install `xdg-user-dirs`, then run its update command as your regular user (not with `sudo`) after logging into the desktop. It creates standard folders such as `~/Documents`, `~/Downloads`, `~/Music`, `~/Pictures`, and `~/Videos`:

Install the tool that manages standard user folders:

```bash
sudo pacman -S xdg-user-dirs
```

Create or update the folders for the current user:

```bash
xdg-user-dirs-update
```

To use localized folder names, set `LANG` in your locale configuration before running `xdg-user-dirs-update`. The command records the folder paths in `~/.config/user-dirs.dirs`; edit that file if you want different names or locations.

### Install a desktop environment

Choose one desktop environment, or install only a window manager if you prefer a minimal setup:

| Desktop | Example install command | Display manager options |
|---|---|---|
| KDE Plasma | `sudo pacman -S plasma kde-applications` | `sddm` |
| GNOME | `sudo pacman -S gnome` | `gdm` |
| Xfce | `sudo pacman -S xfce4 xfce4-goodies` | `lightdm lightdm-gtk-greeter` |

The commands above install the desktop package groups shown in the table. Run the one for the desktop you chose.

For Xfce, install and configure LightDM's greeter before enabling it. Other desktops and window managers can use a different display manager or start from a TTY. Install the desktop packages, then enable the corresponding display manager at boot:

For KDE Plasma, enable SDDM at boot:

```bash
sudo systemctl enable sddm
```

For GNOME, enable GDM at boot instead:

```bash
sudo systemctl enable gdm
```

For Xfce, configure LightDM's greeter first, then enable LightDM:

```bash
sudo systemctl enable lightdm
```

Do not enable more than one display manager. To start the chosen display manager now for testing, run:

```bash
sudo systemctl start <display-manager>
```

### Configure PipeWire audio

PipeWire, its PulseAudio and ALSA compatibility layers, and WirePlumber (the session manager) were installed with the base system. Its user services are socket-activated when the user logs in; no system-wide service enable is needed. Log out and back in (or reboot), then check audio in the desktop's sound settings. Do not run PulseAudio alongside `pipewire-pulse`.

### Enable NetworkManager, Bluetooth, and printing

NetworkManager was installed with the base system. Enable these system services:

Install Bluetooth tools (CUPS was installed with the base system):

```bash
sudo pacman -S bluez bluez-utils
```

Enable and start NetworkManager now:

```bash
sudo systemctl enable --now NetworkManager.service
```

Enable and start Bluetooth now:

```bash
sudo systemctl enable --now bluetooth.service
```

Enable and start printing now:

```bash
sudo systemctl enable --now cups.service
```

Use the desktop's network and Bluetooth settings, or `nmcli` and `bluetoothctl`. CUPS provides the printing service; add printer drivers as needed and open `http://localhost:631` to configure printers. Some printers require a vendor or model-specific driver package.

### Install and enable a firewall

Choose **one** firewall frontend. Do not enable both UFW and firewalld; both manage firewall rules and can conflict. These commands install and enable the selected service immediately and at boot.

For firewalld:

```bash
sudo pacman -S firewalld
sudo systemctl enable --now firewalld.service
```

For UFW:

```bash
sudo pacman -S ufw
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw enable
sudo systemctl enable --now ufw.service
```

If you administer this machine over SSH, allow SSH before enabling UFW (`sudo ufw allow OpenSSH`) to avoid locking yourself out. Check status with `sudo firewall-cmd --state` for firewalld or `sudo ufw status verbose` for UFW. Open only the ports/services you need.

### Install Plymouth with the BGRT default theme

Plymouth provides a graphical boot splash and passphrase prompt. Install it after the first boot, then add its initramfs hook and kernel options so it can display during the LUKS unlock. Arch's Plymouth package includes the `bgrt` theme, which displays the firmware logo when supported.

Install Plymouth and select `bgrt`, rebuilding the initramfs:

```bash
sudo pacman -S plymouth
sudo plymouth-set-default-theme -R bgrt
```

Edit `/etc/mkinitcpio.conf` and add `plymouth` immediately after `udev` in the existing `HOOKS` line, preserving the current encryption and LVM hooks. For the hook line used earlier in this guide:

```text
HOOKS=(base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt lvm2 filesystems fsck)
```

Rebuild the initramfs after editing:

```bash
sudo mkinitcpio -P
```

Edit `/boot/refind_linux.conf` and add `quiet splash` to the kernel options, keeping the existing `cryptdevice=...`, root device, and `rw` options. For example, the guide's entry becomes:

```text
"Boot Arch" "quiet splash cryptdevice=UUID=<LUKS_UUID>:cryptlvm root=/dev/mapper/archlinux--vg-root rw"
```

Replace `<LUKS_UUID>` with the UUID already recorded in that file. Confirm the `plymouth` hook is present and the initramfs rebuild completed before rebooting; keep a working boot entry or the Arch ISO available in case the display setup needs troubleshooting. Firmware without BGRT logo support may show no vendor logo.

## Optional Fortnite and EACv2 setup

After completing the Arch installation and desktop setup, follow [POST-Fortnite-EACv2-Instructions.md](POST-Fortnite-EACv2-Instructions.md) for the optional Epic Games Launcher, Fortnite, and EACv2 configuration.
