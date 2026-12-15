#!/bin/bash
# Caracal GNOME desktop-environment setup.
# Runs inside the Silverblue-based caracal-gnome image, after the shared
# package installs in build.sh. Intel/AMD only — no NVIDIA variant yet.
#
# Pattern follows ublue-os/bazzite's GNOME branch: strip the Fedora GNOME
# default apps that Caracal replaces (Bazaar, its own setup wizard), add the
# few GNOME-native helpers, compile the vendored AppIndicator extension and
# our gschema overrides, and keep GDM as the display manager (GDM provides
# the lock screen for GNOME sessions and runs GNOME Initial Setup when no
# account exists, which is the first-boot account wizard).

set -ouex pipefail

gnome_gui_packages=(
  firewall-config
  libappindicator-gtk3
  libayatana-appindicator-gtk3
  openssh-askpass
  gnome-tweak-tool
  # GNOME Initial Setup creates the primary account on first boot. GDM runs it
  # as a dedicated session whenever it finds no user accounts, which is what
  # the Caracal installer leaves behind (Anaconda deploys the image only). Do
  # not replace it with a Caracal-side bootstrap account: any existing account
  # makes GDM skip the wizard, leaving the install without a user-chosen
  # password.
  gnome-initial-setup
)

# Fedora GNOME defaults that Caracal does not need or replaces:
# gnome-software      -> replaced by Bazaar (Flatpak)
# gnome-tour          -> no interactive tour; Caracal setup covers first run
# gnome-system-monitor -> replaced by mission-center-style tooling later; keep the image lean
# gnome-shell-extension-* -> stock extensions that clutter a curated desktop
gnome_packages_to_remove=(
  gnome-classic-session
  gnome-extensions-app
  gnome-software
  gnome-system-monitor
  gnome-tour
  gnome-shell-extension-apps-menu
  gnome-shell-extension-background-logo
  gnome-shell-extension-launch-new-instance
  gnome-shell-extension-places-menu
  gnome-shell-extension-window-list
)

dnf5 -y install "${gnome_gui_packages[@]}"
dnf5 -y remove "${gnome_packages_to_remove[@]}" || true

# GDM's first-boot account setup is the only account-creation path on this
# image; fail the build rather than ship an install with no way to create a
# login.
rpm -q gnome-initial-setup >/dev/null || {
  echo "ERROR: gnome-initial-setup is missing; GDM would have no first-boot account setup." >&2
  exit 1
}

# Materialize the system groups the Kinoite base compose bakes into
# /etc/group but the Silverblue base only defines in /usr/lib/group
# (Fedora 44 usr-merged group DB). NSS merges /usr/lib/group, so getent
# finds these groups and groupadd refuses them as existing — but
# shadow-utils (useradd/groupadd) reads /etc/group directly, so without these
# lines useradd/usermod with --groups fails, and `ujust first-run` cannot add
# the user to the audio/realtime groups.
for entry in 'audio:x:63:' 'video:x:39:' 'input:x:104:' 'render:x:105:'; do
  grp="${entry%%:*}"
  grep -q "^${grp}:" /etc/group || echo "$entry" >> /etc/group
done
# Vendored AppIndicator + KStatusNotifierItem extension (system tray for the
# Caracal audio controller and other Qt AppIndicator apps).
glib-compile-schemas \
  /usr/share/gnome-shell/extensions/appindicatorsupport@rgcjonas.gmail.com/schemas

# Vendored App Grid Wizard extension (organizes the app grid into category
# folders; opt-in via its Quick Settings toggle on first login).
glib-compile-schemas \
  /usr/share/gnome-shell/extensions/app-grid-wizard@mirzadeh.pro/schemas

# Keep Caracal Audio Controller tray-only in GNOME. The RPM ships a launcher
# entry (/usr/share/applications/caracal-audio-controller.desktop) alongside
# an autostart entry (/etc/xdg/autostart/caracal-audio-controller.desktop),
# both scoped OnlyShowIn=KDE.
#   - Launcher: scope it to KDE so it does not clutter the GNOME app grid.
#   - Autostart: drop the KDE scoping — gnome-session honors OnlyShowIn and
#     would skip the entry, so the tray icon never appears. NoDisplay is kept
#     (tray-only) and does not affect autostart.
# This must run after the package install: the system_files/gnome overlay
# copy is overwritten by the RPM's own autostart file during
# `dnf5 install caracal-audio-controller` in build.sh.
if [[ -f /usr/share/applications/caracal-audio-controller.desktop ]]; then
  sed -i '/^OnlyShowIn=/d; /^Categories=/a OnlyShowIn=KDE;' \
    /usr/share/applications/caracal-audio-controller.desktop
fi
if [[ -f /etc/xdg/autostart/caracal-audio-controller.desktop ]]; then
  cat >/etc/xdg/autostart/caracal-audio-controller.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Caracal Audio Controller
Comment=Start the Caracal audio tray controller
NoDisplay=true
Exec=caracal-audio-controller
TryExec=caracal-audio-controller
Icon=caracal-audio-controller
Terminal=false
X-GNOME-Autostart-enabled=true
StartupNotify=false
EOF
fi

# Caracal defaults: default wallpaper (caracal-silloutte), favorite apps,
# enabled extensions, dark color scheme. Recompile so the overrides apply.
rm -f /usr/share/glib-2.0/schemas/gschemas.compiled
glib-compile-schemas /usr/share/glib-2.0/schemas

# dconf update compiles all dconf databases, including the gdm wallpaper db
# under system_files/gnome/etc/dconf/db/gdm.d/. GDM's greeter reads the gdm
# dconf profile (system-db:gdm) so the login/lock screen shows the Caracal
# silloutte wallpaper. dconf is a gnome-shell dependency; install it
# explicitly if the base drops it.
command -v dconf >/dev/null || dnf5 -y install dconf
dconf update

dnf5 -y remove --no-autoremove glib2-devel || true
