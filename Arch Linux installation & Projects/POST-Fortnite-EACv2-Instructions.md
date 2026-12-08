# Post-install Fortnite and EACv2 setup

Use this guide only after completing [the Arch installation](instructions.md), including the first-boot checks. These steps add the repositories, signed kernel and boot path needed to prepare Arch for Easy Anti-Cheat Linux v2 (EACv2), then install Epic Games Launcher and Fortnite.

Epic launched Fortnite on Linux in beta on December 2, 2026. Its Linux version runs the Windows game through Proton, and Epic directs players to use its new Epic Games Launcher and complete the EAC setup for their distribution. EACv2 checks the boot chain and kernel state, so installing the launcher alone is not enough. Requirements and support can change; read the current [Epic Linux instructions](https://www.epicgames.com/help/c-34254770/c-38015632/can-i-play-fortnite-on-linux-a22610900) and the [CachyOS EACv2 guide](https://wiki.cachyos.org/configuration/easy_anti_cheat/) before changing firmware keys or boot configuration.

## 1. Prepare firmware

In firmware setup, enable UEFI mode, TPM 2.0 (AMD fTPM or Intel PTT), and IOMMU (AMD-Vi or Intel VT-d). Leave Secure Boot disabled for now. You will enroll keys and enable it after installing the signed EAC boot components.

Keep your normal rEFInd Arch boot working before proceeding. Secure Boot key enrollment changes which boot files firmware accepts. If this computer dual-boots another operating system, plan for its boot requirements before changing keys.

## 2. Add the CachyOS repositories

Use CachyOS's current [instructions for adding repositories to an existing Arch install](https://wiki.cachyos.org/features/optimized_repos/#adding-our-repositories-to-an-existing-arch-linux-install). The official repository setup script configures the matching repository set for the CPU and installs the keyring and mirror lists. It may also install CachyOS's pacman build; read the current notes on that page before accepting the script's changes.

The official automated setup currently uses these commands:

Download CachyOS's repository setup archive:

```bash
curl -fLO https://mirror.cachyos.org/cachyos-repo.tar.xz
```

Extract the setup script and related files:

```bash
tar -xvf cachyos-repo.tar.xz
```

Enter the extracted setup directory:

```bash
cd cachyos-repo
```

Review the repository setup script before running it:

```bash
less cachyos-repo.sh
```

Configure the repositories and install their keyring and mirror lists:

```bash
sudo ./cachyos-repo.sh
```

Follow any prompts, then update the full system:

```bash
sudo pacman -Syu
```

This performs a complete system upgrade with the configured repositories.

Reboot if the update replaces core packages or the kernel. Do not mix partial upgrades with the CachyOS repositories.

## 3. Install the EAC kernel and boot components

The CachyOS EAC guide provides the supported manual setup for rEFInd. Follow its **rEFInd** boot-manager instructions from start to finish; this is important because the signed systemd-boot must be installed as a separate firmware entry while rEFInd remains your normal boot manager. Do not run `bootctl install` for this rEFInd arrangement.

The current base package set in CachyOS's guide is:

```bash
sudo pacman -S sbctl sbsigntools tpm2-tools efibootmgr \
  cachyos-eac-signing-key cachyos-settings linux-cachyos-eac \
  systemd-boot-cachyos-signed
```

This installs Secure Boot tools, the EAC signing files, kernel, and signed boot manager.

Add the kernel module package that matches your hardware, as specified by the official guide:

| Hardware or module | EAC kernel package |
|---|---|
| NVIDIA Turing (GTX 16 / RTX 20) or newer | `linux-cachyos-eac-nvidia-open` |
| NVIDIA Maxwell, Pascal, or Volta | `linux-cachyos-eac-nvidia-580xx` |
| ZFS | `linux-cachyos-eac-zfs` |
| Realtek 2.5 GbE using `r8125-dkms` | `linux-cachyos-eac-r8125` |

Install only the packages you need. The EAC kernel will not load arbitrary DKMS modules; choose the matching signed module package where one is provided. Do not sign the CachyOS EAC kernel or signed systemd-boot with your own key. The official guide covers enrolling your key together with the CachyOS EAC certificate, signing your normal rEFInd and Arch boot files, creating the separate firmware entry, and building the required EAC kernel command line.

Follow the guide's firmware-specific notes. In particular, its Secure Boot enrollment steps differ for some ASUS and Gigabyte boards. Verify that your ESP is mounted at `/boot`, as required by its rEFInd instructions.

## 4. Verify the EAC boot before installing Fortnite

Enable Secure Boot in firmware only after completing the CachyOS guide's key enrollment and signing steps. Boot the separate **CachyOS EAC** firmware entry once; the normal boot should continue to use rEFInd. Do not select the EAC kernel from rEFInd, because that does not perform the EAC boot flow.

Run the CachyOS verifier from the EAC boot:

```bash
sudo eac-status
```

This checks firmware, kernel, signatures, and EAC command-line requirements.

Resolve every failed check. The current guide expects all checks to pass, including Secure Boot, TPM, the trusted CachyOS EAC certificate, IOMMU, kernel lockdown, module signature enforcement, disabled kexec, and the required kernel command line. If the `eac-status` command is unavailable, follow the current CachyOS guide's verification steps and install any package it specifies.

## 5. Install Epic Games Launcher from Flathub

The Flathub package is a community-provided, proprietary, **unverified** Epic Games Launcher package; Epic does not maintain or support this Flatpak. Epic's official Linux page currently offers its own Linux installer, but lists only Ubuntu, Debian, and Fedora as tested distributions. The Flatpak may behave differently from Epic's supported installer, and the launcher is still in Preview.

Install Flatpak and add Flathub if it is not already configured:

```bash
sudo pacman -S flatpak
```

Install Flatpak support. Then add Flathub if it is not already configured:

```bash
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
```

Log out and back into the desktop if required, then install and launch the Flathub package:

```bash
flatpak install flathub com.epicgames.launcher
```

Launch Epic Games Launcher:

```bash
flatpak run com.epicgames.launcher
```

Sign into your Epic account in the launcher, find Fortnite in your library, and install it. Allow enough free disk space for the game and its Proton data. When the game offers to install its EAC system service, accept. If Fortnite will not launch from this Flatpak, compare its behavior with the official Epic launcher build and the current Epic and CachyOS troubleshooting instructions; do not bypass EAC checks.

## 6. Boot into Fortnite

Use the CachyOS guide's **BootNext** procedure or choose **CachyOS EAC** from the firmware's one-time boot menu. After a gaming session, the one-time firmware selection should return to the normal rEFInd boot on the next restart. Keep the regular Arch boot for maintenance and for hardware or DKMS modules that are not supported by the EAC kernel.

### Current references

- [Epic: Can I play Fortnite on Linux?](https://www.epicgames.com/help/c-34254770/c-38015632/can-i-play-fortnite-on-linux-a22610900)
- [Epic Games Launcher for Linux](https://launcher.epicgames.com/)
- [Flathub: Epic Games Launcher](https://flathub.org/en/apps/com.epicgames.launcher)
- [CachyOS: Easy Anti-Cheat Linux v2](https://wiki.cachyos.org/configuration/easy_anti_cheat/)
- [CachyOS: Add repositories to an existing Arch install](https://wiki.cachyos.org/features/optimized_repos/#adding-our-repositories-to-an-existing-arch-linux-install)
