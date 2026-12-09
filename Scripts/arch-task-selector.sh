#!/usr/bin/env bash
set -Eeuo pipefail

# Interactive Arch Linux task selector inspired by Debian tasksel.
# Install dependencies with: sudo pacman -S --needed whiptail

readonly SCRIPT_NAME=${0##*/}
readonly -a TASKS=(gnome plasma xfce cinnamon mate lxde lxqt ssh-server web-server print-server laptop standard-tools)
readonly -a DESKTOP_TASKS=(gnome plasma xfce cinnamon mate lxde lxqt)
declare -A LABELS KEYS PACKAGES CONFIG_DIRS LOCAL_DIRS CACHE_DIRS SERVICES

LABELS[gnome]='GNOME'
KEYS[gnome]='gnome-shell'
PACKAGES[gnome]='gnome gnome-extra'
CONFIG_DIRS[gnome]='dconf gnome-session gnome-control-center gnome-initial-setup-done nautilus evolution goa-1.0 gnome-boxes'
LOCAL_DIRS[gnome]='gnome-shell gnome-control-center-faces gnome-software gnome-background-properties nautilus evolution tracker gvfs-metadata'
CACHE_DIRS[gnome]='gnome-software tracker3 evolution'

LABELS[plasma]='KDE Plasma'
KEYS[plasma]='plasma-desktop'
PACKAGES[plasma]='plasma-desktop plasma-workspace plasma-login-manager plasma-pa plasma-nm bluedevil powerdevil kscreen plasma-systemmonitor kinfocenter kde-gtk-config breeze-gtk xdg-desktop-portal-kde plasma-firewall plasma-browser-integration kdeplasma-addons kwallet-pam kwalletmanager dolphin dolphin-plugins kio-extras kio-admin gwenview ark okular spectacle konsole kate kcalc partitionmanager ffmpegthumbs kdegraphics-thumbnailers kimageformats qt6-imageformats'
CONFIG_DIRS[plasma]='kdeglobals plasma-org.kde.plasma.desktop-appletsrc'
LOCAL_DIRS[plasma]='kactivitymanagerd plasma'
CACHE_DIRS[plasma]='ksycoca6 kioexec'

LABELS[xfce]='Xfce'
KEYS[xfce]='xfce4-session'
PACKAGES[xfce]='xfce4 xfce4-goodies lightdm lightdm-gtk-greeter xdg-desktop-portal-gtk'
CONFIG_DIRS[xfce]='xfce4'
LOCAL_DIRS[xfce]='xfce4'
CACHE_DIRS[xfce]='xfce4'

LABELS[cinnamon]='Cinnamon'
KEYS[cinnamon]='cinnamon'
PACKAGES[cinnamon]='cinnamon cinnamon-translations lightdm lightdm-gtk-greeter nemo-fileroller xdg-desktop-portal-gtk'
CONFIG_DIRS[cinnamon]='cinnamon nemo'
LOCAL_DIRS[cinnamon]='cinnamon nemo'
CACHE_DIRS[cinnamon]='cinnamon'

LABELS[mate]='MATE'
KEYS[mate]='mate-session-manager'
PACKAGES[mate]='mate mate-extra lightdm lightdm-gtk-greeter xdg-desktop-portal-gtk'
CONFIG_DIRS[mate]='mate caja'
LOCAL_DIRS[mate]='mate caja'
CACHE_DIRS[mate]='mate'

LABELS[lxqt]='LXQt'
KEYS[lxqt]='lxqt-session'
PACKAGES[lxqt]='lxqt sddm xdg-desktop-portal-lxqt'
CONFIG_DIRS[lxqt]='lxqt'
LOCAL_DIRS[lxqt]='lxqt'
CACHE_DIRS[lxqt]='lxqt'

LABELS[lxde]='LXDE'
KEYS[lxde]='lxsession'
PACKAGES[lxde]='lxde lxdm'
CONFIG_DIRS[lxde]='lxde lxsession'
LOCAL_DIRS[lxde]='lxde'
CACHE_DIRS[lxde]='lxde'

# System tasks corresponding to common tasksel choices, plus a practical
# Arch base-utilities task.
LABELS[ssh-server]='SSH server'
KEYS[ssh-server]='openssh'
PACKAGES[ssh-server]='openssh'
SERVICES[ssh-server]='sshd.service'
LABELS[web-server]='Web server (nginx)'
KEYS[web-server]='nginx'
PACKAGES[web-server]='nginx'
SERVICES[web-server]='nginx.service'
LABELS[print-server]='Print server'
KEYS[print-server]='cups'
PACKAGES[print-server]='cups cups-pdf system-config-printer'
SERVICES[print-server]='cups.service'
LABELS[laptop]='Laptop support'
KEYS[laptop]='tlp'
PACKAGES[laptop]='tlp acpid bluez bluez-utils brightnessctl'
LABELS[standard-tools]='Standard system utilities'
KEYS[standard-tools]='man-db'
PACKAGES[standard-tools]='man-db man-pages texinfo bash-completion less git nano'

die() { printf '%s: %s\n' "$SCRIPT_NAME" "$*" >&2; exit 1; }

# Profile entries can name either a package or a pacman package group. Expand
# groups against the local database so deselection can remove their members.
installed_task_packages() {
    local task=$1 entry
    local -a entries=()
    read -r -a entries <<< "${PACKAGES[$task]}"
    for entry in "${entries[@]}"; do
        if pacman -Qq "$entry" >/dev/null 2>&1; then
            printf '%s\n' "$entry"
        else
            pacman -Qqg "$entry" 2>/dev/null || true
        fi
    done
}

for cmd in pacman whiptail; do
    command -v "$cmd" >/dev/null 2>&1 || die "Required command '$cmd' is missing. Install whiptail with: sudo pacman -S --needed libnewt"
done

[[ ${EUID} -ne 0 ]] || die 'Run this as your regular user; the script will use sudo for pacman.'
command -v sudo >/dev/null 2>&1 || die 'sudo is required.'

declare -A INSTALLED SELECTED
for task in "${TASKS[@]}"; do
    INSTALLED[$task]=0
    SELECTED[$task]=0
    for key in ${KEYS[$task]}; do
        if pacman -Qq "$key" >/dev/null 2>&1; then
            INSTALLED[$task]=1
            SELECTED[$task]=1
            break
        fi
    done
done

# Prefer the currently running session when package state alone is ambiguous.
current_session="${XDG_CURRENT_DESKTOP-}:${DESKTOP_SESSION-}"
current_session=${current_session,,}
case "$current_session" in
    *gnome*) SELECTED[gnome]=1 ;;
    *kde*|*plasma*) SELECTED[plasma]=1 ;;
    *xfce*) SELECTED[xfce]=1 ;;
    *cinnamon*) SELECTED[cinnamon]=1 ;;
    *mate*) SELECTED[mate]=1 ;;
    *lxqt*) SELECTED[lxqt]=1 ;;
esac

checklist=()
for task in "${TASKS[@]}"; do
    state=OFF
    [[ ${SELECTED[$task]} -eq 1 ]] && state=ON
    status=''
    [[ ${INSTALLED[$task]} -eq 1 ]] && status='(installed)'
    checklist+=("$task" "${LABELS[$task]} $status" "$state")
done

if ! choices=$(whiptail --title 'Arch task selector' \
    --checklist 'Select the system tasks to keep or install. Deselecting an installed task removes its listed packages.' \
    20 78 8 "${checklist[@]}" 3>&1 1>&2 2>&3); then
    printf 'Cancelled; no changes made.\n'
    exit 0
fi

for task in "${TASKS[@]}"; do SELECTED[$task]=0; done
for task in $choices; do
    task=${task//\"/}
    [[ -v LABELS[$task] ]] && SELECTED[$task]=1
done

declare -a TO_INSTALL=() TO_REMOVE=() ADDED=() REMOVED=()
declare -A KEEP_PACKAGES
for task in "${TASKS[@]}"; do
    if [[ ${SELECTED[$task]} -eq 1 ]]; then
        while IFS= read -r package; do
            [[ -n $package ]] && KEEP_PACKAGES[$package]=1
        done < <(installed_task_packages "$task")
    fi
done
for task in "${TASKS[@]}"; do
    if [[ ${SELECTED[$task]} -eq 1 && ${INSTALLED[$task]} -eq 0 ]]; then
        read -r -a list <<< "${PACKAGES[$task]}"
        TO_INSTALL+=("${list[@]}")
        ADDED+=("$task")
    elif [[ ${SELECTED[$task]} -eq 0 && ${INSTALLED[$task]} -eq 1 ]]; then
        while IFS= read -r package; do
            if [[ ! -v KEEP_PACKAGES[$package] ]] && pacman -Qq "$package" >/dev/null 2>&1; then
                TO_REMOVE+=("$package")
            fi
        done < <(installed_task_packages "$task")
        REMOVED+=("$task")
    fi
done

if ((${#TO_INSTALL[@]} == 0 && ${#TO_REMOVE[@]} == 0)); then
    whiptail --title 'No changes needed' --msgbox 'Your installed system tasks already match the selection.' 8 60
    exit 0
fi

summary=''
if ((${#ADDED[@]})); then
    summary+="Install:"
    for task in "${ADDED[@]}"; do summary+=$'\n  • '"${LABELS[$task]}"; done
fi
if ((${#REMOVED[@]})); then
    summary+=$'\n\nRemove managed packages for:'
    for task in "${REMOVED[@]}"; do summary+=$'\n  • '"${LABELS[$task]}"; done
    summary+=$'\n\nPacman may remove dependencies that are no longer needed.'
fi
whiptail --title 'Confirm task changes' --yesno "$summary" 18 75 || { printf 'Cancelled; no changes made.\n'; exit 0; }

sudo -v
if ((${#TO_INSTALL[@]})); then
    # Shared audio components are installed when Plasma is selected, but are
    # intentionally not part of any removal list.
    for task in "${ADDED[@]}"; do
        if [[ $task == plasma ]]; then
            TO_INSTALL+=(pipewire-pulse wireplumber)
            break
        fi
    done
    mapfile -t TO_INSTALL < <(printf '%s\n' "${TO_INSTALL[@]}" | sort -u)
    sudo pacman -S --needed "${TO_INSTALL[@]}"
fi

for task in "${ADDED[@]}"; do
    for service in ${SERVICES[$task]-}; do
        sudo systemctl enable --now "$service"
    done
done

for task in "${REMOVED[@]}"; do
    for service in ${SERVICES[$task]-}; do
        sudo systemctl disable --now "$service" 2>/dev/null || true
    done
done

if ((${#TO_REMOVE[@]})); then
    # De-duplicate packages that appear in more than one profile.
    mapfile -t TO_REMOVE < <(printf '%s\n' "${TO_REMOVE[@]}" | sort -u)
    sudo pacman -Rns -- "${TO_REMOVE[@]}"
fi

has_added_desktop=0
has_removed_desktop=0
for task in "${ADDED[@]}"; do
    for desktop_task in "${DESKTOP_TASKS[@]}"; do
        [[ $task == "$desktop_task" ]] && has_added_desktop=1
    done
done
for task in "${REMOVED[@]}"; do
    for desktop_task in "${DESKTOP_TASKS[@]}"; do
        [[ $task == "$desktop_task" ]] && has_removed_desktop=1
    done
done
if ((has_added_desktop && has_removed_desktop)); then
    for task in "${REMOVED[@]}"; do
        [[ -n ${CONFIG_DIRS[$task]-}${LOCAL_DIRS[$task]-}${CACHE_DIRS[$task]-} ]] || continue
        if whiptail --title "Remove ${LABELS[$task]} user data?" \
            --yesno "Remove ${LABELS[$task]} configuration, local data, and cache directories from $HOME? This cannot be undone." 10 74; then
            read -r -a paths <<< "${CONFIG_DIRS[$task]}"
            for name in "${paths[@]}"; do [[ -e "$HOME/.config/$name" || -L "$HOME/.config/$name" ]] && rm -rf -- "$HOME/.config/$name"; done
            read -r -a paths <<< "${LOCAL_DIRS[$task]}"
            for name in "${paths[@]}"; do [[ -e "$HOME/.local/share/$name" || -L "$HOME/.local/share/$name" ]] && rm -rf -- "$HOME/.local/share/$name"; done
            read -r -a paths <<< "${CACHE_DIRS[$task]}"
            for name in "${paths[@]}"; do [[ -e "$HOME/.cache/$name" || -L "$HOME/.cache/$name" ]] && rm -rf -- "$HOME/.cache/$name"; done
        fi
    done
fi

whiptail --title 'Task changes complete' \
    --msgbox 'Package changes are complete. For desktop changes, log out or reboot and choose the session from your display manager.' 9 74
