#!/bin/bash
# Caracal Niri image build script.
#
# Minimal Wayland desktop on the generic fedora-bootc base (no KDE/GNOME
# payload): niri compositor + Dank Material Shell (DMS) as the session shell,
# greetd + dms-greeter as the login screen. Caracal branding and the Kanagawa
# Dragon theme are preset out of the box. The Caracal audio-production stack
# (realtime tuning, JACK/PipeWire, DAWs, plugins, Wine/Yabridge) is installed
# here too: the music workflow is the core of Caracal OS and no image ships
# without it.
#
# Pattern follows Zena's bootc build (references/Zena), adapted to Caracal:
# no CachyOS kernel (OGC kernel is swapped in install-kernel before this
# script), no Nix, no systemd-homed, no MangoWC -- just Niri with DMS.

set -ouex pipefail

DESKTOP="niri"

# The rpm database can come through the container layer commit in a
# transiently unreadable state (seen on Fedora 45: "database disk image is
# malformed" on the first dnf run). Verify and rebuild if needed.
if ! rpm -q rpm &>/dev/null; then
  echo "WARNING: rpm database unreadable after layer commit; rebuilding"
  rpmdb --rebuilddb
  rpm -q rpm
fi

# Tooling the generic fedora-bootc base lacks: rsync (system_files overlay
# below) and dnf5-plugins (COPR enablement).
dnf5 -y install rsync dnf5-plugins

# System files (configs, skel, units, theme). The audio-production pieces of
# the shared overlay are installed separately below; the KDE/GNOME user-setup,
# Bazaar, Homebrew, Waydroid and virtualization files stay out.
rsync -rvKlO /ctx/system_files/${DESKTOP}/ /

# The niri image is built from fedora-bootc and only overlays selected shared
# files, so install the tmpfiles rule that fixes the installer /var/spool
# failure (see the file) explicitly. Every other flavor gets it from the
# full shared overlay rsync in build.sh/build-stage.sh.
install -Dm0644 \
  /ctx/system_files/shared/usr/lib/tmpfiles.d/caracal-var-spool.conf \
  /usr/lib/tmpfiles.d/caracal-var-spool.conf

echo "caracal" >/etc/hostname

SCRIPTS_DIR="/ctx/scripts"

# ── Repositories ─────────────────────────────────────────────────────────────
# retries: COPR downloads hit transient TLS resets on some networks; librepo's
# default of 2 is not enough.
printf '%s\n' 'max_parallel_downloads=10' 'retries=20' >>/etc/dnf/dnf.conf

# set_copr_priority: pin a COPR's packages ahead of/behind other repos.
set_copr_priority() {
  local owner="$1"
  local project="$2"
  local priority="$3"
  local repo_file="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:${owner}:${project}.repo"

  [[ -f "${repo_file}" ]] || return 0

  if grep -q '^priority=' "${repo_file}"; then
    sed -i "s/^priority=.*/priority=${priority}/" "${repo_file}"
  else
    printf 'priority=%s\n' "${priority}" >>"${repo_file}"
  fi
}

coprs=(
  # Niri + DMS session (current Dux channels: dux-repo carries dms-greeter's
  # successor dux-greeter and the dux-qt-runtime library it requires; the old
  # avengemedia/danklinux dms-greeter is built without an embedded runtime
  # and cannot load the stale dux-qt-base on Qt 6.12)
  yalter/niri
  duxlabs/dms
  duxlabs/dux-repo
  # Audio-production stack (same COPRs as build.sh / build-stage.sh)
  ycollet/audinux
  teervo/DISTRHO
  ublue-os/packages
  ublue-os/staging
  tumillanino/caracal-packages
)

for copr in "${coprs[@]}"; do
  echo "Enabling copr: $copr"
  dnf5 -y copr enable "${copr}"
done

# Patrickl's wine-staging-dev provides the new-WoW64 Wine stack used by
# yabridge for Windows VSTs. wine-tkg-dev is a best-effort fallback.
if dnf5 -y copr enable patrickl/wine-staging-dev; then
  set_copr_priority patrickl wine-staging-dev 80
else
  echo "WARNING: failed to enable patrickl/wine-staging-dev; falling back to patrickl/wine-tkg-dev." >&2
fi
if dnf5 -y copr enable patrickl/wine-tkg-dev; then
  set_copr_priority patrickl wine-tkg-dev 90
else
  echo "WARNING: failed to enable patrickl/wine-tkg-dev; wine packages come from patrickl/wine-staging-dev." >&2
fi

# niri from yalter's COPR wins over anything Fedora ships; the DMS/dux stack
# (dux-qt-runtime, dux-search, matugen, greeter deps) comes next.
set_copr_priority yalter niri 1
set_copr_priority duxlabs dms 2
set_copr_priority duxlabs dux-repo 2

# The COPR download endpoint intermittently resets TLS on some networks; dnf's
# retry loop can exhaust on the 1 kB repo key fetch while big package downloads
# succeed. Pin each COPR key locally (same key, fetched with generous curl
# retries) and point the repo files at it -- signature verification stays on.
mkdir -p /etc/pki/copr
for repo_file in /etc/yum.repos.d/_copr*.repo; do
  key_url=$(grep -m1 '^gpgkey=' "$repo_file" | sed 's/^gpgkey=//')
  [ -z "${key_url}" ] && continue
  key_path="/etc/pki/copr/$(basename "${repo_file}" .repo).gpg"
  curl --retry 20 --retry-all-errors --retry-delay 2 -fsSL "${key_url}" -o "${key_path}"
  sed -i "s|^gpgkey=.*|gpgkey=file://${key_path}|" "${repo_file}"
done

# Terra + RPM Fusion: media codecs (full ffmpeg, freeworld plugins) and the
# remaining audio packages. The generic bootc base does not ship the RPM
# Fusion signing keys, so install distribution-gpg-keys first.
dnf5 -y install distribution-gpg-keys

# SC2016: single-quote intentional — $releasever is a dnf URL template, expanded by dnf, not by bash
# shellcheck disable=SC2016
install_terra_release() {
  if ! dnf -y install --best --nogpgcheck \
      --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' \
      terra-release; then
    echo "WARNING: terra-release install failed; rebuilding rpm database and retrying"
    rpmdb --rebuilddb
    dnf -y install --best --nogpgcheck \
      --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' \
      terra-release
  fi
}
install_terra_release

RELEASEVER="$(rpm -E %fedora)"
curl -fL --retry 3 --retry-delay 2 -o /tmp/rpmfusion-nonfree-release.rpm \
  "https://download1.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${RELEASEVER}.noarch.rpm"
curl -fL --retry 3 --retry-delay 2 -o /tmp/rpmfusion-free-release.rpm \
  "https://download1.rpmfusion.org/free/fedora/rpmfusion-free-release-${RELEASEVER}.noarch.rpm"
# RPM 6 (Fedora 45+) no longer keeps imported keys as rpmdb gpg-pubkey
# entries, so a fresh base trusts nothing beyond its own keyring. Import the
# rpmfusion signing keys so the release RPMs verify.
rpmkeys --import \
  "/usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-free-fedora-${RELEASEVER}" \
  "/usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-nonfree-fedora-${RELEASEVER}"
rpm -Uvh /tmp/rpmfusion-nonfree-release.rpm /tmp/rpmfusion-free-release.rpm
rm -f /tmp/rpmfusion-nonfree-release.rpm /tmp/rpmfusion-free-release.rpm

# ── Base desktop packages ────────────────────────────────────────────────────
packages=(
  # Compositor + shell (niri pulls xwayland-satellite + xorg-x11-server-Xwayland)
  niri
  dms
  dux-greeter
  greetd
  # dux-greeter (binary still /usr/bin/dms-greeter) and DMS refuse to start
  # without the Dux Qt runtime; dux-qt-runtime provides libdux-qt-runtime.so.0.
  # dux-search provides the dsearch service; matugen and Material Symbols are
  # used by DMS theming (previously pulled in by the old dms package).
  dux-qt-runtime
  dux-search
  matugen
  material-symbols-fonts

  # Default applications
  ghostty
  nautilus
  glycin-thumbnailer

  # Themes and fonts (DMS needs Inter + Fira Code + Material Symbols)
  adw-gtk3-theme
  papirus-icon-theme
  fira-code-fonts
  rsms-inter-fonts
  default-fonts
  default-fonts-core-emoji
  google-noto-color-emoji-fonts
  glibc-all-langpacks

  # Portals and session plumbing
  xdg-desktop-portal
  xdg-desktop-portal-gtk
  xdg-desktop-portal-gnome
  xdg-user-dirs
  xdg-terminal-exec
  xdg-utils
  wl-clipboard
  gvfs
  gnome-keyring
  gnome-keyring-pam
  pinentry-gnome3

  # Hardware support
  NetworkManager
  NetworkManager-wifi
  NetworkManager-bluetooth
  NetworkManager-config-connectivity-fedora
  bluez
  pipewire
  pipewire-pulse
  pipewire-alsa
  wireplumber
  alsa-sof-firmware
  alsa-firmware
  # Fedora split linux-firmware into subpackages: the metapackage alone ships
  # no ucode, so WiFi/BT silently break (seen on IdeaPad 14IAU7: AX201 needs
  # iwlwifi-mvm, iwlbluetooth for intel/ibt-*; dvm/mld cover other Intel NICs).
  linux-firmware
  iwlwifi-mvm-firmware
  iwlwifi-dvm-firmware
  iwlwifi-mld-firmware
  iwlbluetooth-firmware
  cups
  cups-pk-helper
  fwupd
  power-profiles-daemon
  thermald

  # System
  chrony
  firewalld
  plymouth
  plymouth-system-theme
  bootupd

  # Virtualization guests (BIB qcow2/VM testing)
  qemu-guest-agent
  spice-vdagent

  # Applications
  flatpak

  # Shell and CLI/dev tools (mirror the base image's base_system_packages and
  # the CLI tools its base ships: zsh, neovim, git, vim, ripgrep, tree...)
  zsh
  neovim
  git-core
  vim-enhanced
  ripgrep
  tree
  distrobox
  libxcrypt-compat
  python3-tkinter
  python3-icoextract
)

dnf5 -y install "${packages[@]}"

# ── Homebrew ────────────────────────────────────────────────────────────────
# The shared base images get the ublue-os/brew overlay through build.sh's full
# rsync of /system_files/shared (merged from the brew stage in the
# Containerfile). Niri overlays selected files only, so bring the brew files in
# explicitly; brew-setup.service extracts /usr/share/homebrew.tar.zst to
# /home/linuxbrew/.linuxbrew on first boot.
brew_files=(
  etc/profile.d/brew.sh
  etc/profile.d/brew-bash-completion.sh
  etc/security/limits.d/30-brew-limits.conf
  usr/lib/systemd/system-preset/01-homebrew.preset
  usr/lib/systemd/system/brew-setup.service
  usr/lib/systemd/system/brew-update.service
  usr/lib/systemd/system/brew-update.timer
  usr/lib/systemd/system/brew-upgrade.service
  usr/lib/systemd/system/brew-upgrade.timer
  usr/share/fish/vendor_conf.d/ublue-brew.fish
  usr/share/homebrew.tar.zst
)
for brew_file in "${brew_files[@]}"; do
  install -Dm0644 "/ctx/system_files/shared/${brew_file}" "/${brew_file}"
done
sed -Ei "s/secure_path = (.*)/secure_path = \1:\/home\/linuxbrew\/.linuxbrew\/bin/" /etc/sudoers

# dms pulls alacritty in as a weak dependency; this image ships Ghostty only
# (xdg-terminal-exec resolves com.mitchellh.ghostty.desktop).
dnf5 -y remove alacritty

# ── Shared audio-production payload ─────────────────────────────────────────
# The shared overlay carries the Caracal audio stack. Niri is a minimal image,
# so only the audio-production and shell/dev pieces are overlaid -- KDE/GNOME
# user setup, Bazaar, Waydroid and virtualization stay out. The console
# first-boot wizard is included because greetd has no graphical account setup.
shared_files=(
  usr/share/pipewire/pipewire.conf.d/99-caracal-pro-audio.conf
  usr/share/wireplumber/wireplumber.conf.d/80-alsa-baseline.conf
  usr/share/wireplumber/wireplumber.conf.d/99-flatpak-volume-normalization.conf
  usr/share/wireplumber/wireplumber.conf.d/bluez.conf
  usr/lib/udev/rules.d/60-schedulers.rules
  usr/lib/udev/rules.d/90-audio-hardware.rules
  usr/lib/modprobe.d/90-caracal-midi-controller-quirks.conf
  usr/libexec/caracal-setup-audio-profiles
  usr/libexec/caracal-wine-execmod
  usr/libexec/caracal-cpu-performance
  usr/libexec/caracal-console-firstboot
  usr/lib/systemd/system/caracal-wine-execmod.service
  usr/lib/systemd/system/caracal-cpu-performance.service
  usr/share/caracal/version-pins
  usr/share/caracal-cli/bling.sh
  usr/share/ublue-os/homebrew/caracal-cli.Brewfile
  usr/share/ublue-os/ghostty/config
  usr/share/ublue-os/just/10-caracal-helper.just
  usr/share/ublue-os/just/20-caracal-cli.just
  usr/share/ublue-os/just/60-caracal-firstrun.just
  usr/share/ublue-os/just/80-caracal-daw.just
  usr/share/ublue-os/just/83-caracal-audio.just
  usr/share/ublue-os/just/85-caracal-plugins.just
)
for shared_file in "${shared_files[@]}"; do
  mode=0644
  case "${shared_file}" in
  usr/libexec/*) mode=0755 ;;
  esac
  install -Dm"${mode}" "/ctx/system_files/shared/${shared_file}" "/${shared_file}"
done

# ── Audio-production stack ──────────────────────────────────────────────────
# Caracal's core is the audio workstation. Package sets mirror build.sh (the
# main image) so Niri ships the same music workflow; only the shell differs.
wine_bridge_packages=(
  yabridge
  wine
  wine-mono
  wine-dxvk
  winetricks
  ntsync-autoload
  pipewire-wineasio
)

copr_audio_workflow_packages=(
  vst-DISTRHO-drumsynth.x86_64
  vst-DISTRHO-eqinox.x86_64
  vst-DISTRHO-vitalium.x86_64
  Carla-mao
)

optional_audio_workflow_packages=(
  libcurl-gnutls
)

audio_tooling_packages=(
  ublue-os-just
  zenity
  realtime-setup
  caracal-audio-controller
  caracal-software-installer
)

hardware_audio_packages=(
  alsa-tools-firmware
  midisport-firmware
)

hardware_diagnostic_packages=(
  usbutils
  pciutils
  i2c-tools
  ddcutil
  evtest
)

audio_device_packages=(
  alsa-utils
  alsa-plugins-jack
  a2jmidid
  ffado
  libusb1
  hidapi
  v4l-utils
)

audio_server_packages=(
  pipewire-jack-audio-connection-kit
  jack-audio-connection-kit-dbus
  qjackctl
  pavucontrol
  pulseaudio-utils
  pipewire-alsa
  pipewire-utils
  helvum
  rtkit
  tuned-profiles-realtime
  wireplumber
  easyeffects
)

media_codec_packages=(
  lame
  flac
  libavcodec-freeworld
  gstreamer1-plugins-bad-freeworld
  gstreamer1-plugins-good
  gstreamer1-plugins-ugly
  gstreamer1-libav
)

audio_application_packages=(
  ardour9
  qtractor
  hydrogen
)

fedora_audio_plugin_packages=(
  lsp-plugins-clap
  lsp-plugins-lv2
  calf
  guitarix
)

daw_runtime_packages=(
  kernel-tools
  libX11
  libXext
  libXcursor
  libXrandr
  libXinerama
  libXv
  dpkg
  libbsd
)

if ! dnf5 -y install \
  "${wine_bridge_packages[@]}" \
  "${copr_audio_workflow_packages[@]}" \
  "${audio_tooling_packages[@]}" \
  "${hardware_audio_packages[@]}" \
  "${hardware_diagnostic_packages[@]}" \
  "${audio_device_packages[@]}" \
  "${audio_server_packages[@]}" \
  "${media_codec_packages[@]}" \
  "${audio_application_packages[@]}" \
  "${fedora_audio_plugin_packages[@]}" \
  "${daw_runtime_packages[@]}"; then

  echo "WARNING: Primary audio stack installation failed. Retrying with the Patrickl Wine COPRs still enabled..."

  dnf5 -y install \
    "${wine_bridge_packages[@]}" \
    "${copr_audio_workflow_packages[@]}" \
    "${audio_tooling_packages[@]}" \
    "${hardware_audio_packages[@]}" \
    "${hardware_diagnostic_packages[@]}" \
    "${audio_device_packages[@]}" \
    "${audio_server_packages[@]}" \
    "${media_codec_packages[@]}" \
    "${audio_application_packages[@]}" \
    "${fedora_audio_plugin_packages[@]}" \
    "${daw_runtime_packages[@]}"
fi

for optional_package in "${optional_audio_workflow_packages[@]}"; do
  dnf5 -y install "${optional_package}" || {
    echo "WARNING: optional package '${optional_package}' is unavailable; continuing." >&2
  }
done

# Full ffmpeg from RPM Fusion instead of the free build, when the base ships it.
if rpm -q ffmpeg-free &>/dev/null; then
  dnf -y swap 'ffmpeg-free' 'ffmpeg' --allowerasing
fi

install_wine_stack() {
  dnf5 -y install --allowerasing "${wine_bridge_packages[@]}"
  dnf5 -y mark user \
    wine \
    wine-mono \
    wine-dxvk \
    winetricks \
    yabridge \
    ntsync-autoload \
    pipewire-wineasio ||
    true
}

validate_wine_stack() {
  echo "Checking for mandatory Wine and Yabridge binaries..."
  rpm -q \
    yabridge.x86_64 \
    winetricks || {
    echo "CRITICAL ERROR: required Wine RPMs are missing!" >&2
    dnf5 list installed "wine*" "yabridge*" "winetricks*" || true
    exit 1
  }

  local wine_found=0
  local wine_bin=""
  local bin
  for bin in /usr/bin/wine /usr/bin/wine64 /usr/sbin/wine /usr/sbin/wine64 /opt/wine-tkg/bin/wine /opt/wine-tkg/bin/wine64; do
    if [[ -x "$bin" ]]; then
      wine_found=1
      wine_bin="$bin"
      echo "Found Wine at $bin"
      break
    fi
  done

  if [[ $wine_found -eq 0 ]]; then
    echo "CRITICAL ERROR: Wine loader not found in expected locations!" >&2
    dnf5 list installed "wine*" || true
    ls -l /usr/bin/wine* /usr/sbin/wine* /opt/wine-tkg/bin/wine* 2>/dev/null || true
    exit 1
  fi

  local wineboot_found=0
  local wineboot_bin=""
  for bin in /usr/bin/wineboot /usr/sbin/wineboot /opt/wine-tkg/bin/wineboot; do
    if [[ -x "$bin" ]]; then
      wineboot_found=1
      wineboot_bin="$bin"
      echo "Found wineboot at $bin"
      break
    fi
  done

  if [[ $wineboot_found -eq 0 ]]; then
    echo "CRITICAL ERROR: wineboot not found!" >&2
    dnf5 list installed "wine*" || true
    ls -l /usr/bin/wine* /usr/sbin/wine* /opt/wine-tkg/bin/wine* 2>/dev/null || true
    exit 1
  fi

  if ! command -v yabridgectl &>/dev/null; then
    echo "CRITICAL ERROR: yabridgectl not found!" >&2
    exit 1
  fi

  source /usr/share/caracal/version-pins
  local wine_version=""
  wine_version="$("${wine_bin}" --version 2>/dev/null || true)"
  echo "Wine version: ${wine_version:-unknown}"
  if [[ "${wine_version}" != wine-${WINE_VERSION}* ]]; then
    echo "CRITICAL ERROR: expected Patrickl's wine-staging-dev Wine ${WINE_VERSION} stack, got '${wine_version:-unknown}'." >&2
    dnf5 list installed "wine*" "yabridge*" "winetricks*" || true
    exit 1
  fi

  echo "Checking for 32-bit Windows support through Wine WoW64..."
  local wow64_prefix
  wow64_prefix="$(mktemp -d /tmp/caracal-wow64-check.XXXXXX)"
  if ! WINEPREFIX="${wow64_prefix}" WINEDEBUG=-all "${wineboot_bin}" -u; then
    WINEPREFIX="${wow64_prefix}" wineserver -w 2>/dev/null || true
    rm -rf "${wow64_prefix}"
    echo "CRITICAL ERROR: Wine cannot initialize a temporary WoW64 prefix." >&2
    dnf5 list installed "wine*" || true
    exit 1
  fi
  local wine_i386_cmd=""
  for bin in \
    /usr/lib64/wine-wow64/wine/i386-windows/cmd.exe \
    /usr/lib/wine/i386-windows/cmd.exe \
    /usr/lib64/wine/i386-windows/cmd.exe; do
    if [[ -f "$bin" ]]; then
      wine_i386_cmd="$bin"
      break
    fi
  done
  local pe32_output=""
  if [[ -n "${wine_i386_cmd}" ]]; then
    pe32_output="$(WINEPREFIX="${wow64_prefix}" WINEDEBUG=-all "${wine_bin}" "${wine_i386_cmd}" /c ver 2>/dev/null || true)"
  fi
  if [[ -z "${wine_i386_cmd}" ]] || ! grep -qi 'Microsoft Windows' <<<"${pe32_output}"; then
    WINEPREFIX="${wow64_prefix}" wineserver -w 2>/dev/null || true
    rm -rf "${wow64_prefix}"
    echo "WARNING: Wine could not run a PE32 program through WoW64 at build time." >&2
    echo "On the deployed composefs root this is handled by caracal-wine-execmod.service;" >&2
    echo "the build-time overlay can legitimately fail this check, so it is non-fatal." >&2
    dnf5 list installed "wine*" || true
    return 0
  fi
  WINEPREFIX="${wow64_prefix}" wineserver -w 2>/dev/null || true
  rm -rf "${wow64_prefix}"

  echo "Wine and Yabridge validation successful."
}

# Post-install check for Wine (handles the "0KiB" metapackage case)
if ! command -v wine &>/dev/null && ! command -v wine64 &>/dev/null && ! [[ -x /opt/wine-tkg/bin/wine ]]; then
  echo "CRITICAL: Wine binaries missing after installation. Reinstalling Patrickl Wine stack..."
  install_wine_stack
fi

install_wine_stack
validate_wine_stack

# The audio package set brings in pcsc-lite-libs; dracut's 73pcsc module then
# fails initramfs generation because the pcscd daemon it requires is not
# installed. This image has no smart-card boot requirement, so omit the module
# from the initramfs.
mkdir -p /usr/lib/dracut/dracut.conf.d
cat >/usr/lib/dracut/dracut.conf.d/60-caracal-niri.conf <<'EOF'
omit_dracutmodules+=" pcsc "
EOF

# Fedora 44 keeps supplementary groups in the usr-merged /usr/lib/group: NSS
# resolves them (so getent/groupadd refuse them as existing) but useradd
# reads /etc/group directly. Materialize them so user creation with
# supplementary groups works on first boot (same fix as build-gnome-de.sh).
for entry in 'audio:x:63:' 'video:x:39:' 'input:x:104:' 'render:x:105:'; do
  grp="${entry%%:*}"
  grep -q "^${grp}:" /etc/group || echo "$entry" >>/etc/group
done

# ── DAW defaults ─────────────────────────────────────────────────────────────
# Realtime audio permissions for DAWs (REAPER, Ardour, Bitwig, Wine/Yabridge
# plugin hosts), matching the Caracal audio images. Users join the `audio`
# group to get rtprio/memlock; limits apply system-wide and to user services.
mkdir -p /etc/security/limits.d
cat >/etc/security/limits.d/audio.conf <<'EOF'
@audio    -  rtprio     95
@audio    -  memlock    unlimited
@realtime -  rtprio     95
@realtime -  memlock    unlimited
EOF

mkdir -p /usr/lib/systemd/system.conf.d /usr/lib/systemd/user.conf.d
cat >/usr/lib/systemd/system.conf.d/90-caracal-audio.conf <<'EOF'
[Manager]
DefaultLimitMEMLOCK=infinity
DefaultLimitRTPRIO=95
EOF
cat >/usr/lib/systemd/user.conf.d/90-caracal-audio.conf <<'EOF'
[Manager]
DefaultLimitMEMLOCK=infinity
DefaultLimitRTPRIO=95
EOF

# CPU governor: low-latency performance mode, applied by cpupower.service and
# caracal-cpu-performance.service at boot.
mkdir -p /etc/sysconfig
echo 'START_OPTS="--governor performance"' >/etc/sysconfig/cpupower

# Ensure the realtime group exists for the limits above.
getent group realtime >/dev/null || groupadd -r realtime

# The overlay rsync drops exec bits: restore them for the helper scripts.
chmod +x \
  /usr/libexec/dms-greeter-sync.sh \
  /usr/libexec/dms-greeter-sync-trigger.sh \
  /usr/libexec/caracal-niri-user-setup \
  /usr/libexec/caracal-setup-audio-profiles \
  /usr/libexec/caracal-cpu-performance \
  /usr/libexec/caracal-wine-execmod

# Compile the dconf system database (icon theme, dark color scheme).
dconf update

# ── Session entry ────────────────────────────────────────────────────────────
# dms-greeter launches the user session straight from greetd (no session
# manager); silence niri-session's startup chatter so the greeter console
# stays clean.
sed -i 's|^Exec=.*|Exec=bash -c "niri-session > /dev/null 2>\&1"|' \
  /usr/share/wayland-sessions/niri.desktop

# ── SELinux: greeter state dirs must be writable by the xdm_t domain ────────
# greetd runs its sessions confined as xdm_t. The dms-greeter package owns
# /var/cache/dms-greeter and /var/lib/greeter, but Fedora's policy labels
# /var/cache/* as var_t and /var/lib/* as var_lib_t, and xdm_t may create in
# neither. The greeter then dies instantly on its first cache write (EACCES),
# greetd exhausts its restart limit, and the boot stalls on the plymouth
# splash.
# Map both trees onto xdm_var_lib_t -- the type xdm_t is allowed to
# manage (it is what GDM's /var/lib/gdm uses) -- and relabel at boot, before
# greetd starts. file_contexts.local keeps matchpathcon correct for
# restorecon passes and fresh relabels; the explicit security.selinux xattr
# in the tmpfiles rule below is what actually fixes the label on a bootc
# switch, where the local fcontext entries are lost in the /etc merge.
mkdir -p /etc/selinux/targeted/contexts/files
local_fc=/etc/selinux/targeted/contexts/files/file_contexts.local
touch "${local_fc}"
grep -q '/var/lib/greeter' "${local_fc}" || cat >>"${local_fc}" <<'EOF'
/var/lib/greeter(/.*)?        system_u:object_r:xdm_var_lib_t:s0
/var/cache/dms-greeter(/.*)?  system_u:object_r:xdm_var_lib_t:s0
EOF
cat >/etc/tmpfiles.d/caracal-niri-greeter.conf <<'EOF'
# Label the DMS greeter state for xdm_t (see build-niri.sh SELinux note).
# The dms-greeter package's own 'd' lines create the dirs (our file adds
# only the labels, so its modes/owners stay authoritative). The explicit
# security.selinux xattr (T = recursive) is needed because on a bootc
# SWITCH the target system's /etc/selinux/.../file_contexts.local wins the
# ostree /etc merge, discarding the entries appended in the image; the
# policy catch-all /var/.* -> var_t then applies. Do NOT add z/Z here: for
# the same path systemd-tmpfiles sorts entries by type ('Z' after 'T'),
# so Z's restorecon would match the catch-all and relabel back to var_t,
# silently undoing this line (seen on-device: T set xdm_var_lib_t, then Z
# reverted it and dms-greeter died on EACCES).
T /var/lib/greeter - - - - security.selinux=system_u:object_r:xdm_var_lib_t:s0
T /var/cache/dms-greeter - - - - security.selinux=system_u:object_r:xdm_var_lib_t:s0
EOF

# ── Flathub ──────────────────────────────────────────────────────────────────
# System-wide Flathub so the Flatpak portal app catalogs are populated.
curl --retry 3 -Lo /etc/flatpak/remotes.d/flathub.flatpakrepo \
  https://dl.flathub.org/repo/flathub.flatpakrepo
echo "Default=true" | tee -a /etc/flatpak/remotes.d/flathub.flatpakrepo >/dev/null
flatpak remote-add --if-not-exists --system flathub /etc/flatpak/remotes.d/flathub.flatpakrepo
flatpak remote-modify --system --enable flathub

# ── Services ─────────────────────────────────────────────────────────────────
system_services=(
  # Creates the primary account on a fresh ISO install before greetd starts, so
  # dms-greeter has a user to show. No-op once an account exists.
  caracal-niri-firstboot.service
  greetd.service
  flatpak-theme.service
  thermald.service
  chronyd.service
  firewalld.service
  # Audio production: realtime limits, CPU governor, and the composefs Wine
  # execmod workaround required by yabridge.
  realtime-setup.service
  realtime-entsk.service
  cpupower.service
  caracal-cpu-performance.service
  caracal-wine-execmod.service
  # Extracts /usr/share/homebrew.tar.zst to /home/linuxbrew/.linuxbrew on first
  # boot (same brew setup as the base/gnome images).
  brew-setup.service
)

user_services=(
  dms.service
  dms-watch.path
  dsearch.service
  dms-greeter-sync-trigger.service
  caracal-niri-setup.service
  gnome-keyring-daemon.socket
  gnome-keyring-daemon.service
)

systemctl enable "${system_services[@]}"

# The generic fedora-bootc base defaults to multi-user.target; the desktop
# session stack (greetd, plymouth splash, graphical-session.target for DMS)
# requires graphical.target as the boot default.
systemctl set-default graphical.target

# Mask services that just slow boot or fight the image (none of the KDE/GNOME
# update plumbing exists on this base, but NetworkManager-wait-online is
# present via NetworkManager and only delays boot).
systemctl mask NetworkManager-wait-online.service
# On composefs bootc deployments `/` is a read-only overlay, so the root
# options in /etc/fstab can never be applied and systemd-remount-fs always
# fails ("overlay: No changes allowed in reconfigure"), leaving the system
# degraded and printing a Failed Units banner in every login shell. Fedora's
# documented workaround (gitlab.com/fedora/ostree/sig/-/issues/72) is to mask
# the unit and rely on kernel command-line root options only.
systemctl mask systemd-remount-fs.service

preset_file="/usr/lib/systemd/system-preset/01-caracal-niri.preset"
touch "$preset_file"
for service in "${system_services[@]}"; do
  echo "enable $service" >>"$preset_file"
done

mkdir -p /etc/systemd/user-preset/
preset_file="/etc/systemd/user-preset/01-caracal-niri.preset"
touch "$preset_file"
for service in "${user_services[@]}"; do
  echo "enable $service" >>"$preset_file"
done
systemctl --global preset-all

# ── Branding ─────────────────────────────────────────────────────────────────
# Caracal logo, wallpapers, Plymouth watermark, EFI icon, os-release identity.
bash "${SCRIPTS_DIR:-/ctx/scripts}/branding.sh"

# ── Container signature policy ───────────────────────────────────────────────
# Same policy as the other Caracal images (see build.sh tail).
install -Dm0644 /ctx/cosign.pub /etc/pki/containers/caracal.pub
install -Dm0644 /ctx/signing/containers/policy.json /etc/containers/policy.json
install -Dm0644 /ctx/signing/containers/registries.d/caracal.yaml /etc/containers/registries.d/caracal.yaml

# ── Cleanup ──────────────────────────────────────────────────────────────────
rm -rf \
  /var/lib/dnf \
  /var/lib/dpkg \
  /var/lib/alternatives \
  /var/log/dnf* \
  /var/log/hawkey*

rm -rf /usr/etc