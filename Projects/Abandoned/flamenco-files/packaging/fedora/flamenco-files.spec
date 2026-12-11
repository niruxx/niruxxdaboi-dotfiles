Name:           flamenco-files
Version:        0.1.0
Release:        1%{?dist}
Summary:        Material 3 Expressive file manager for Flamenco Shell
# the app: no license chosen yet; bundled fonts: Material Symbols (Apache-2.0), Google Sans (OFL-1.1)
License:        LicenseRef-Unknown AND Apache-2.0 AND OFL-1.1
URL:            https://github.com/niruxx/flamenco-files
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  qt6-qtbase-devel >= 6.7
BuildRequires:  qt6-qtdeclarative-devel >= 6.7
BuildRequires:  desktop-file-utils

Requires:       qt6-qtbase
Requires:       qt6-qtdeclarative
Requires:       qt6-qtsvg
Requires:       qt6-qtimageformats
Requires:       bsdtar
Requires:       util-linux
Recommends:     udisks2
Suggests:       matugen
Suggests:       ffmpegthumbnailer
Suggests:       poppler-utils

%description
A Qt 6 file manager that follows Flamenco Shell's theme live: palette,
light / dark, accent, roundness, fonts and motion. Tabs, grid and list views,
thumbnails, background copy / move with progress, trash with undo, archives,
drives and GTK bookmarks.

%prep
%autosetup

%build
%cmake -DCMAKE_BUILD_TYPE=Release
%cmake_build

%install
%cmake_install

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/%{name}.desktop

%files
%doc README.md
%{_bindir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/scalable/apps/%{name}.svg
%{_datadir}/licenses/%{name}/

%changelog
* Thu Oct 15 2026 niruxxdaboi <perezkyle6@gmail.com> - 0.1.0-1
- First release
