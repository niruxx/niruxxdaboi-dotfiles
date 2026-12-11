#!/usr/bin/env bash
# Build Flamenco Files packages into dist/.
#
#   packaging/build-packages.sh [arch|debian|fedora|all]   (default: all)
#
# Arch uses makepkg when it's installed, otherwise an archlinux container.
# Debian and Fedora always build in a container (podman, or docker), so each
# package links against that distro's own Qt. Set DEBIAN_IMAGE / FEDORA_IMAGE /
# ARCH_IMAGE to build for another release (Qt 6.7 or newer is needed).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
dist="$root/dist"
version="$(sed -n 's/^project(flamenco-files VERSION \([0-9.]*\).*/\1/p' "$root/CMakeLists.txt")"
name="flamenco-files-$version"

DEBIAN_IMAGE="${DEBIAN_IMAGE:-docker.io/library/debian:stable}"
FEDORA_IMAGE="${FEDORA_IMAGE:-docker.io/library/fedora:latest}"
ARCH_IMAGE="${ARCH_IMAGE:-docker.io/library/archlinux:latest}"

engine="$(command -v podman || command -v docker || true)"

say() { printf '\033[1;35m==>\033[0m %s\n' "$*"; }
need_engine() {
    if [ -z "$engine" ]; then
        echo "podman or docker is needed to build the $1 package" >&2
        exit 1
    fi
}

# a clean source tarball of the working tree (no build output, no git)
tarball() {
    mkdir -p "$dist"
    tar -C "$root/.." -czf "$dist/$name.tar.gz" \
        --exclude=build --exclude=dist --exclude=.git \
        --exclude='packaging/arch/src' --exclude='packaging/arch/pkg' --exclude='*.pkg.tar.zst' \
        --transform "s|^$(basename "$root")|$name|" \
        "$(basename "$root")"
}

build_arch() {
    say "Arch Linux package"
    mkdir -p "$dist"
    if command -v makepkg >/dev/null; then
        (cd "$root/packaging/arch" && makepkg -f --noconfirm --cleanbuild)
        mv -f "$root"/packaging/arch/*.pkg.tar.zst "$dist/"
        rm -rf "$root/packaging/arch/src" "$root/packaging/arch/pkg"
    else
        need_engine Arch
        # makepkg refuses to run as root: build as a throwaway user
        "$engine" run --rm -v "$root:/src:ro" -v "$dist:/out" "$ARCH_IMAGE" bash -euc '
            pacman -Syu --noconfirm --needed base-devel cmake qt6-base qt6-declarative qt6-svg qt6-imageformats libarchive >/dev/null
            useradd -m builder
            cp -r /src /home/builder/src && rm -rf /home/builder/src/build
            chown -R builder /home/builder/src
            su builder -c "cd /home/builder/src/packaging/arch && makepkg -f --noconfirm"
            cp /home/builder/src/packaging/arch/*.pkg.tar.zst /out/'
    fi
}

build_debian() {
    say "Debian package ($DEBIAN_IMAGE)"
    need_engine Debian
    tarball
    "$engine" run --rm -v "$dist:/out" -e "NAME=$name" "$DEBIAN_IMAGE" bash -euc '
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq
        apt-get install -y -qq build-essential debhelper cmake qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools >/dev/null
        mkdir -p /build && cd /build
        tar xzf "/out/$NAME.tar.gz"
        cd "$NAME"
        cp -r packaging/debian debian
        dpkg-buildpackage -us -uc -b
        cp ../*.deb /out/'
}

build_fedora() {
    say "Fedora package ($FEDORA_IMAGE)"
    need_engine Fedora
    tarball
    "$engine" run --rm -v "$dist:/out" -v "$root/packaging/fedora:/spec:ro" -e "NAME=$name" "$FEDORA_IMAGE" bash -euc '
        dnf -y -q install rpm-build cmake gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel desktop-file-utils >/dev/null
        mkdir -p ~/rpmbuild/SOURCES
        cp "/out/$NAME.tar.gz" ~/rpmbuild/SOURCES/
        rpmbuild -bb /spec/flamenco-files.spec
        cp ~/rpmbuild/RPMS/*/*.rpm /out/'
}

case "${1:-all}" in
    arch) build_arch ;;
    debian) build_debian ;;
    fedora) build_fedora ;;
    all) build_arch; build_debian; build_fedora ;;
    *) echo "usage: $0 [arch|debian|fedora|all]" >&2; exit 2 ;;
esac

say "Packages in $dist:"
ls -1 "$dist" | grep -E '\.(pkg\.tar\.zst|deb|rpm)$' | sed 's/^/    /'
