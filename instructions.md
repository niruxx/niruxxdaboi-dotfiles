# Arch Linux Installation Guide: LUKS/LVM with rEFInd

This guide focuses on installing Arch Linux with disk encryption, LVM, and rEFInd. It has two installation paths. Choose **one**:

- **[Archinstall](#path-a-archinstall)**: configure the disk and install from the Arch ISO menus.
- **[Manual install](#path-b-manual-install)**: partition, encrypt, configure LVM, and install from shell commands.

Both paths target the same Arch layout and rejoin at [First boot](#first-boot-and-check-refind). The Arch installation is complete after the shared first-boot checks. Later sections are optional post-install instructions for adding a CachyOS EAC boot configuration and, if desired, installing Fortnite.

> **Read before proceeding**
>
> - This is an installation plan, not a tested recipe. Arch, CachyOS, Epic, and anti-cheat requirements can change. Check the current [Easy Anti-Cheat Linux setup information](https://www.easy.ac/support/articles#linux-setup) and CachyOS documentation before changing Secure Boot or installing packages.
> - **The installation paths erase the selected target disk. Back up your data and verify the disk device before running partitioning commands.**

The optional EAC and Fortnite setup is separate from installing Arch. Plain Arch is not a distro Epic lists as tested; that optional setup adds a CachyOS-signed kernel and boot manager for the game session. Game support and tournament availability can change.

## Target Arch layout

Both paths should produce this layout:

| Component | Configuration |
|---|---|
| Firmware | UEFI, Secure Boot initially off |
| EFI System Partition | 1 GiB FAT32, mounted at `/boot` |
| Encrypted partition | Remaining disk space, LUKS |
| LVM | One VG named `archlinux-vg`, one ext4 LV named `root` |
| Home | Directory on `/`, no separate LV |
| Normal boot | rEFInd and the Arch `linux` kernel |
| Optional game boot | CachyOS-signed systemd-boot and `linux-cachyos-eac`, selected with one-time firmware `BootNext` |

The optional EAC setup uses a different signed kernel and boot manager for the game session. Do not sign CachyOS's EAC kernel or signed systemd-boot with your own key.

## Before you start

- Enable **UEFI**, **TPM 2.0** (AMD fTPM or Intel PTT), and **IOMMU** in firmware (AMD-Vi on AMD or VT-d on Intel).
- Leave Secure Boot disabled while installing. It will be enabled after keys and boot files are prepared.
- Boot the current Arch ISO in UEFI mode and connect to the internet.
- Identify the target disk with `lsblk`. The examples below use `/dev/nvme0n1`; substitute your actual disk and partition names throughout.
- GPU notes: AMD's in-tree driver needs no special kernel module. NVIDIA EAC boot requires Turing (GTX 16 / RTX 20) or newer and the `linux-cachyos-eac-nvidia-open` package. DKMS modules will not load in that EAC session.

## Choose an installation path

Complete **Path A or Path B**, not both. After the chosen path, continue at [First boot and check rEFInd](#first-boot-and-check-refind).

## Path A: Archinstall

Boot the Arch ISO, verify networking, and start `archinstall`. Menu names vary by version, so check the configuration summary before confirming the install.

### Configure the disk

1. Choose manual partitioning for the target disk.
2. Create a 1 GiB EFI System Partition, FAT32, mounted at `/boot`.
3. Use the rest of the disk for a LUKS container with LVM inside it. Set a strong passphrase.
4. Create one volume group named `archlinux-vg` and one logical volume named `root`. Format it as ext4 and mount it at `/`. Do not create a separate home volume.
5. Confirm the summary shows the intended disk, ESP at `/boot`, encrypted LVM root, and no other disk selected for formatting.

If your archinstall version cannot set the VG name directly, use the name it creates and follow [Rename the volume group](#rename-the-volume-group-if-needed) before first boot.

### Configure the rest

- Select **rEFInd** if offered. If it is not available, use the bootloader you can install and boot reliably, then install rEFInd from the installed system before continuing. For a systemd-boot fallback, install rEFInd with `pacman -S refind` and `refind-install`, then create `/boot/refind_linux.conf` using the correct LUKS and root options described under [Manual path: install and configure rEFInd](#7-install-and-configure-refind).
- Choose a profile and locale. Include `sudo`, `efibootmgr`, `sbctl`, `tpm2-tools`, and `git` if archinstall does not already install them.
- Install Arch. Reboot into the new system, or use the live environment for any pre-boot corrections below.

### Optional: save or replay archinstall configuration

Use archinstall's **Save configuration** option to save `user_configuration.json`. A separate `user_credentials.json` may contain passwords in plain text: never commit or share it, and remove it after use. Files stored under `/tmp` on the live ISO disappear at reboot.

You can replay a saved configuration with:

```bash
archinstall --config /path/to/user_configuration.json --creds /path/to/user_credentials.json
```

Review the disk target and partition layout in the configuration before replaying: it can erase the selected disk. Check `archinstall --help` for options supported by your installed version. Avoid unattended modes unless you have verified every setting.

### Rename the volume group if needed

Skip this if the VG is already named `archlinux-vg`. Do this before first boot, from the live ISO, with the target system unmounted. Replace `<old-vg>` and device placeholders with values from `vgs`, `lsblk`, and `blkid`.

```bash
cryptsetup open /dev/<luks-partition> cryptlvm  # skip if already open
umount -R /mnt 2>/dev/null
vgchange -an <old-vg>
vgrename <old-vg> archlinux-vg
vgchange -ay archlinux-vg
lvs
```

If archinstall created a separate `home` LV, remove it only on a fresh install with no needed data in it, then extend root:

```bash
lvremove /dev/archlinux-vg/home
lvextend -r -l +100%FREE /dev/archlinux-vg/root
```

If `lvextend -r` cannot grow ext4, run `e2fsck -f /dev/archlinux-vg/root` followed by `resize2fs /dev/archlinux-vg/root`. Mount the root and ESP, remove the `/home` entry from `/mnt/etc/fstab`, then recreate the user's home directory inside the installed system if needed. Do not run these removal commands on a volume containing data you want to keep.

When renaming an existing VG, inspect the installed fstab and rEFInd options for old device paths. UUID-based root references do not change. Update any `/dev/<old-vg>/root` or mapper reference to `/dev/archlinux-vg/root` or `/dev/mapper/archlinux--vg-root`, then rebuild initramfs:

```bash
mount /dev/archlinux-vg/root /mnt
mount /dev/<esp-partition> /mnt/boot
grep -rn '<old-vg>' /mnt/etc/fstab /mnt/boot/refind_linux.conf /mnt/boot/EFI/refind/refind.conf 2>/dev/null
arch-chroot /mnt mkinitcpio -P
umount -R /mnt
```

## Path B: Manual install

These commands create the target layout from the live ISO. Substitute the disk, CPU microcode package, timezone, hostname, and username. **The partitioning commands erase `/dev/nvme0n1`.**

### 1. Prepare the live environment

```bash
ls /sys/firmware/efi/efivars >/dev/null && echo 'UEFI mode confirmed'
timedatectl set-ntp true
ping -c1 archlinux.org
```

For Wi-Fi, connect with `iwctl` (for example, `station <device> connect <SSID>`).

### 2. Partition the disk

```bash
lsblk
sgdisk --zap-all /dev/nvme0n1
sgdisk -n1:0:+1GiB -t1:ef00 -c1:ESP /dev/nvme0n1
sgdisk -n2:0:0 -t2:8309 -c2:cryptlvm /dev/nvme0n1
```

For a SATA disk such as `/dev/sda`, partition names are usually `/dev/sda1` and `/dev/sda2`; NVMe names include `p`, such as `/dev/nvme0n1p1` and `/dev/nvme0n1p2`.

### 3. Create LUKS, LVM, and filesystems

```bash
cryptsetup luksFormat /dev/nvme0n1p2
cryptsetup open /dev/nvme0n1p2 cryptlvm
pvcreate /dev/mapper/cryptlvm
vgcreate archlinux-vg /dev/mapper/cryptlvm
lvcreate -l 100%FREE -n root archlinux-vg

mkfs.fat -F32 /dev/nvme0n1p1
mkfs.ext4 /dev/archlinux-vg/root
mount /dev/archlinux-vg/root /mnt
mount --mkdir /dev/nvme0n1p1 /mnt/boot
```

### 4. Install the base system

Use `amd-ucode` or `intel-ucode` to match your CPU.

```bash
pacstrap -K /mnt base linux linux-firmware amd-ucode \
  lvm2 cryptsetup sudo vim networkmanager refind efibootmgr \
  sbctl tpm2-tools git
genfstab -U /mnt >> /mnt/etc/fstab
arch-chroot /mnt
```

### 5. Configure the system

Run inside the chroot; replace placeholders with your values.

```bash
ln -sf /usr/share/zoneinfo/<Region>/<City> /etc/localtime
hwclock --systohc
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
echo 'LANG=en_US.UTF-8' > /etc/locale.conf
echo '<hostname>' > /etc/hostname
passwd
useradd -m -G wheel <user>
passwd <user>
EDITOR=vim visudo  # uncomment the %wheel line
systemctl enable NetworkManager
```

### 6. Configure initramfs for LUKS and LVM

Edit `/etc/mkinitcpio.conf` and set `HOOKS` with `encrypt` before `lvm2`:

```text
HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt lvm2 filesystems fsck)
```

Then rebuild initramfs:

```bash
mkinitcpio -P
```

This uses the `encrypt` and `cryptdevice=` style. If you choose systemd-based initramfs hooks instead, use `sd-encrypt` and its matching `rd.luks.name=` option; do not mix the two styles.

### 7. Install and configure rEFInd

```bash
refind-install
```

`refind-install` may copy kernel options from the live ISO, which are not suitable for the installed system. Write the installed system's LUKS and root options explicitly:

```bash
LUKS_UUID="$(blkid -s UUID -o value /dev/nvme0n1p2)"
cat > /boot/refind_linux.conf <<EOF
"Boot Arch" "cryptdevice=UUID=${LUKS_UUID}:cryptlvm root=/dev/mapper/archlinux--vg-root rw"
EOF
cat /boot/refind_linux.conf
```

Confirm the UUID is for the LUKS partition and the root path matches the VG. The doubled hyphen in `/dev/mapper/archlinux--vg-root` represents the VG name's hyphen.

### 8. Finish

```bash
exit
umount -R /mnt
reboot
```

Continue with the shared steps below. A manual install does not create an archinstall JSON configuration.

## First boot and check rEFInd

Boot Arch through rEFInd. Confirm it asks for the LUKS passphrase and reaches the installed system. If it fails, boot the live ISO, mount root and ESP, and correct `/boot/refind_linux.conf`. Each entry uses the form `"Label" "kernel options..."`; the LUKS and root options must match the installed layout.

Confirm root and VG after login:

```bash
findmnt /
sudo vgs
```

If desired, hide the EAC kernel from rEFInd because booting it through rEFInd does not perform the required EAC boot flow. Add this to `/boot/EFI/refind/refind.conf`:

```text
dont_scan_files vmlinuz-linux-cachyos-eac
```

## Optional post-install: configure Secure Boot and the EAC boot

Skip this section if you only want a standard Arch installation. The following steps change Secure Boot keys and add a second boot configuration. Follow current CachyOS and `sbctl` documentation as package and firmware behavior can change.

### Prepare Secure Boot for the normal Arch boot

Put the firmware in Setup Mode by clearing its Secure Boot keys while keeping Secure Boot disabled. Then create your own signing keys:

```bash
sudo sbctl status       # Setup Mode should be enabled
sudo sbctl create-keys
```

Do not enroll keys yet. Enroll your keys and the CachyOS EAC certificate together in the next section.

### Add the CachyOS EAC boot

### Add the CachyOS repository

Follow the current official CachyOS instructions for adding its repository to plain Arch, including its signing key, keyring, and mirrorlist. Put `[cachyos]` below `[core]`, `[extra]`, and `[multilib]` so Arch packages take precedence. Do not use a helper script that replaces core system packages unless that is intentional.

Check package availability with your current repository configuration:

```bash
pacman -Si linux-cachyos-eac systemd-boot-cachyos-signed
```

### Install the EAC kernel and signed boot manager

```bash
sudo pacman -S linux-cachyos-eac systemd-boot-cachyos-signed
# NVIDIA only:
# sudo pacman -S linux-cachyos-eac-nvidia-open
```

Do not install `linux-cachyos-eac-headers` for this setup. Do not run `bootctl install`; the signed systemd-boot will be placed at a separate path and firmware entry.

Check that the kernel and initramfs are on the ESP:

```bash
ls -l /boot/vmlinuz-linux-cachyos-eac /boot/initramfs-linux-cachyos-eac.img
```

If the EAC initramfs does not unlock LUKS, check its mkinitcpio hooks and regenerate it with `sudo mkinitcpio -P`.

### Enroll keys

Obtain `cachyos-eac-ca.der` using the current CachyOS EAC instructions. Install the certificate and enroll keys:

```bash
sudo install -Dm644 cachyos-eac-ca.der /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der
sudo sbctl enroll-keys --microsoft --firmware-builtin --custom
# If firmware-builtin keys are unavailable, follow sbctl's guidance and omit that option.
sudo sbctl list-enrolled-keys
```

Confirm the enrolled database includes the CachyOS EAC certificate.

### Sign your Arch boot files

```bash
sudo sbctl sign -s /boot/EFI/refind/refind_x64.efi
sudo sbctl sign -s /boot/vmlinuz-linux
# Sign any rEFInd drivers you use, if applicable.
sudo sbctl list-files
```

Never sign `vmlinuz-linux-cachyos-eac` or the CachyOS signed systemd-boot with your own key. If either is listed by `sbctl`, remove its signing entry and reinstall the relevant package.

### Create a separate firmware entry for CachyOS systemd-boot

The ESP is mounted at `/boot` in this guide.

```bash
ESP=/boot
sudo install -Dm644 /usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed \
  "$ESP/EFI/cachyos-eac/systemd-bootx64.efi"

ESP_DEV="$(findmnt -no SOURCE "$ESP")"
ESP_DISK="/dev/$(lsblk -no PKNAME "$ESP_DEV")"
ESP_PART="$(cat "/sys/class/block/$(basename "$ESP_DEV")/partition")"
sudo efibootmgr --create-only --disk "$ESP_DISK" --part "$ESP_PART" \
  --label 'CachyOS EAC' --loader '\EFI\cachyos-eac\systemd-bootx64.efi'
efibootmgr
```

Check that rEFInd remains first in `BootOrder`. These device-detection commands may need adjustment if the ESP is on a whole-disk device, a RAID setup, or another nonstandard layout.

### Create the EAC systemd-boot entry

Start from the currently working Arch command line so the LUKS and root options are retained, then append the EAC requirements:

```bash
EAC_REQ="lockdown=integrity lsm=landlock,lockdown,yama,integrity,bpf iommu.passthrough=0 intel_iommu=on module.sig_enforce=1 sysctl.kernel.kexec_load_disabled=1"
EAC_OPTS="$(sed -E 's/(^| )(BOOT_IMAGE|initrd)=[^ ]*//g' /proc/cmdline) $EAC_REQ"
echo "$EAC_OPTS"  # verify root= and LUKS options are present
```

`intel_iommu=on` is harmless on AMD; IOMMU must still be enabled in firmware.

```bash
printf 'title   Arch (EAC)\nlinux   /vmlinuz-linux-cachyos-eac\ninitrd  /initramfs-linux-cachyos-eac.img\noptions %s\n' "$EAC_OPTS" \
  | sudo install -Dm644 /dev/stdin /boot/loader/entries/cachyos-eac.conf
printf 'default cachyos-eac.conf\ntimeout 0\n' \
  | sudo install -Dm644 /dev/stdin /boot/loader/loader.conf
```

### Enable Secure Boot

Reboot into firmware setup:

```bash
systemctl reboot --firmware-setup
```

Enable Secure Boot and verify the normal Arch entry still boots through rEFInd. `sudo sbctl status` should report Secure Boot enabled.

### Boot the EAC entry and verify

To play, set the one-time firmware entry and reboot. The following reboot should return to rEFInd:

```bash
N="$(efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\)\* CachyOS EAC.*/\1/p')"
sudo efibootmgr --bootnext "$N" && systemctl reboot
```

You can also choose **CachyOS EAC** from the firmware's one-time boot menu. After boot, verify:

```bash
uname -r                                   # should end in -cachyos-eac
cat /sys/kernel/security/lockdown          # integrity should be active
cat /sys/kernel/security/lsm               # should contain bpf
cat /proc/sys/kernel/kexec_load_disabled   # should be 1
sudo dmesg | grep 'iommu: Default domain'  # check the IOMMU domain
sudo sbctl status                          # Secure Boot should be enabled
```

Use the current CachyOS EAC guide's verification command to inspect the TPM event log. It should show the CachyOS EAC certificate and should not show your own key for the EAC boot.

## Optional post-install: install Fortnite

These steps apply after Arch is installed. Fortnite is not part of the Arch installation itself. For the protected-game configuration described in this guide, first complete the optional EAC setup above and boot the EAC entry.

1. Enable `[multilib]` in `/etc/pacman.conf`, then run `sudo pacman -Syu`.
2. Install graphics support: AMD users typically need `vulkan-radeon` and `lib32-vulkan-radeon`. NVIDIA users need the supported open kernel module for the EAC boot and their regular driver for the normal Arch boot.
3. Follow Epic's current Linux launcher and player instructions, then install Fortnite through the launcher. The launcher and game flow may change; check Epic's current guidance.
4. When prompted to install the anti-cheat systemd service on first launch, accept. It runs while the protected game is running.

## Optional EAC and Fortnite troubleshooting

- **Game reports an unsupported system:** confirm you booted via the **CachyOS EAC** firmware entry, not rEFInd, and check `/proc/cmdline` for every required EAC option.
- **Your own key appears in the EAC TPM log:** check that you did not sign an EAC file. Remove the signing entry, reinstall `linux-cachyos-eac` and `systemd-boot-cachyos-signed`, and recopy the signed boot manager.
- **The machine boots rEFInd instead of EAC:** `BootNext` may not have been set or firmware may have dropped the entry. Recreate the firmware entry and retry.
- **No LUKS prompt or root not found:** confirm the kernel command line includes the correct LUKS and root options and that the initramfs contains the matching encryption and LVM hooks.
- **A module fails to load in the EAC boot:** DKMS modules are unsigned and unavailable with this setup. Use a supported shipped module or boot the normal Arch kernel.
- **Windows dual boot:** this guide does not configure Windows dual boot. Plan the boot entries and Secure Boot key enrollment for both systems before changing firmware keys.
