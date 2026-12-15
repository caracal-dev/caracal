[![Codacy Badge](https://app.codacy.com/project/badge/Grade/7b8ddd4445ff4a9aab0672ecf7abf35f)](https://app.codacy.com/gh/caracal-dev/caracal/dashboard?utm_source=gh&utm_medium=referral&utm_content=&utm_campaign=Badge_grade)[![build_image badge](https://github.com/caracal-dev/caracal/actions/workflows/build.yml/badge.svg)](https://github.com/caracal-dev/caracal/actions/workflows/build.yml)[![build iso badge](https://github.com/caracal-dev/caracal/actions/workflows/build-disk.yml/badge.svg)](https://github.com/caracal-dev/caracal/actions/workflows/build-disk.yml)[![Ask DeepWiki](https://deepwiki.com/badge.svg)](https://deepwiki.com/caracal-dev/caracal)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/images/caracal-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/images/caracal-banner-light.png">
  <img src="assets/images/caracal-banner-light.png" alt="Caracal OS">
</picture>

A custom [bootc](https://github.com/bootc-dev/bootc) image built on Fedora Kinoite (KDE Plasma), tuned from the ground up for audio production. Caracal-OS delivers a fast, immutable Linux desktop with a lean core production stack ready on first boot, while the larger DAW, plugin, instrument, and utility catalog is handled by the bundled Caracal Software Installer.

A GNOME desktop build (`caracal-gnome`) is also published from the same source for users who prefer a GNOME/Silverblue workflow — same audio stack, kernel, and first-run setup, with the Caracal silloutte wallpaper as the default. A GNOME DX variant (`caracal-gnome-dx`) combines that desktop with the developer-workstation additions.

---

## What's Inside

### Performance

- **OGC/Bazzite kernel** — replaces the stock Fedora kernel with Universal Blue's pre-built OGC kernel RPMs
- **CPU governor** — defaults to `performance` mode through `cpupower`, with a Caracal service fallback that reapplies the governor and CPU energy preference for low-latency DAWs
- **Realtime/memlock limits** — `@audio` and `@realtime` groups preconfigured with `rtprio 95` and unlimited memlock through both PAM and `systemd`
- Preconfigured Wine/Yabridge compatibility for using Windows VST plugins

### Core DAWs (included)

| DAW      | Notes                          |
| -------- | ------------------------------ |
| Ardour 9 | Full-featured professional DAW |
| Qtractor | MIDI/audio sequencer           |
| Carla    | Plugin host / patchbay         |

**Also included in the base image:**

- Hydrogen
- QjackCtl
- Yabridge, Wine, and Winetricks for Windows VST workflows

**Optional DAWs** (install after first boot via `ujust`):

```
ujust install-reaper
ujust install-renoise
ujust install-bitwig
ujust uninstall-reaper
ujust uninstall-renoise
ujust uninstall-bitwig
```

For the broader optional catalog, launch the bundled Caracal Software Installer from the app launcher, or open the terminal UI with:

```bash
ujust software-installer
```

### Plugins & Instruments

Caracal now keeps the image smaller by preinstalling a focused plugin set and moving the larger plugin library into the Software Installer. Installer-managed plugins are installed in the user's home plugin folders where possible, so they survive image updates cleanly without rpm layering.

**Included out of the box:**

- LSP Plugins (`lsp-plugins-vst`, `lsp-plugins-clap`, `lsp-plugins-lv2`)
- Calf
- Guitarix
- Vitalium (Vital without the online stuff)
- DISTRHO DrumSynth
- DISTRHO EQuinox
- Carla LV2 integration

### Caracal Software Installer

The Caracal Software Installer is the main way to expand the system after first boot. It provides a curated audio catalog with a desktop GUI, terminal UI, and CLI helpers, so Caracal can stay lean while still making common music-production installs easy.

It can install and uninstall software across categories, queue multiple selections in one run, detect already-installed entries, and use the right install path for the package: `/opt` or `/usr/local` for system apps when needed, and user-local plugin folders such as `~/.vst3`, `~/.clap`, and `~/.lv2` for plugins that do not need system integration.

**Optional installs available through Caracal Software Installer include:**

- DAWs: REAPER, Renoise, Bitwig Studio, Mixbus, Zrythm, Helio, Stargate
- Instruments: Cardinal, VCV Rack 2, Surge XT, Decent Sampler, SunVox, Virtual ANS, Dexed, Loopino, Odin2, OB-Xf, TAL-Noisemaker, Wavetable, Yoshimi
- Effects: Dragonfly Reverb, BYOD, Neural Amp Modeler, AIDA-X, Audio Assault plugins, ChowDSP plugins, Zam Plugin Suite, DPF plugins, TAL plugins
- Utilities: MuseScore Studio, BambooTracker, MilkyTracker, Declick, RTCQS

**Windows VST support:**

- Wine + Yabridge — run Windows VST2/VST3 plugins natively inside Linux DAWs

### Getting More Plugins

If you are coming from Windows, the easiest path is:

1. Start with the Caracal Software Installer.
2. If what you want is not there yet, check [LinuxDAW.org](https://linuxdaw.org/), which is a useful Linux plugin catalog.
3. Download Linux plugin builds in formats like `VST3`, `CLAP`, or `LV2`.
4. Copy the downloaded plugin into your home plugin folders:
   - `~/.vst3`
   - `~/.clap`
   - `~/.lv2`
5. Re-scan plugins in your DAW or restart the DAW.

If those folders do not exist yet, you might not have run the 'ujust first-run' step. To set this up, open Ghostty and run 'ujust first-run'. On Linux, folders that start with a `.` are hidden by default, so in a file manager you may need to enable "Show Hidden Files" first. You can do this by pressing Ctrl+H while in the Home directory.

### Audio Stack

- JACK (`jack-audio-connection-kit`, `qjackctl`, `ffado` for FireWire interfaces)
- PipeWire + ALSA bridge (`pipewire-alsa`, `pavucontrol`)
- Core audio workflow tools aimed at low-latency Linux production

### Shell & Tooling

- Zsh, Neovim, Ghostty, 7zip, Distrobox, Zenity
- Oh My Zsh setup through `ujust first-run`
- Homebrew-managed shell extras through `ujust first-run`: `atuin`, `eza`, `ugrep`, `zoxide`, and `bash-preexec`

### Developer Experience Image

Caracal also publishes a heavier DX variant for development workstations. It keeps the audio-production base image and adds Docker CE, VSCodium, flatpak-builder, Cockpit, libvirt/QEMU tooling, Incus/LXC, Podman extras, tracing/profiling tools, and common VM/container helpers.

A GNOME DX variant (`caracal-gnome-dx`) layers the same developer additions on the GNOME desktop image above. It is published as a container image only — no ISO or disk image is built for it.

After switching to a DX image, run:

```bash
ujust dx-group
```

Then reboot, or log out and back in, so Docker, Incus, libvirt, and serial-device group membership applies.

### GNOME Image

Caracal publishes a GNOME desktop variant (`caracal-gnome`, built on Fedora Silverblue) alongside the default KDE image. It carries the same kernel, low-latency audio stack, Wine/yabridge bridge, Waydroid, virtualization, and first-run setup, with GNOME-native defaults:

- Default wallpaper: **Caracal Silloutte** (`caracal-silloutte.png`)
- AppIndicator tray support so the Caracal audio controller runs on GNOME
- App Grid Wizard preinstalled: turn on its Quick Settings toggle to organize the app grid into category folders (opt-in on first login)
- Stock Fedora GNOME apps that Caracal replaces (gnome-software, gnome-tour, and friends) are removed; `gnome-initial-setup` is kept because it is the first-boot account wizard
- GDM login/lock screen shows the Caracal silloutte wallpaper with the Caracal logo. On ISO installs GDM runs GNOME Initial Setup on first boot when no account exists, which creates the username/password, timezone, language, and keyboard layout; the Caracal setup wizard then runs on the new user's first login

The GNOME ISO is produced by the same disk-build workflow (matrix `-gnome` suffix) and is included in the S3/R2 artifact upload when `upload-to-s3` is enabled on `workflow_dispatch`.

### Niri Image

Caracal publishes a minimal Niri desktop variant (`caracal-niri`, built on the
generic Fedora bootc base) that keeps the full Caracal music-production stack
on top of Niri and [Dank Material Shell](https://github.com/duxlabs-dev/dux-shell):

- **niri** as the session: the scrollable-tiling Wayland compositor, with Dank Material Shell (DMS; renamed to Dux Shell in v2.0) on top for the panel, launcher, notifications, lock screen, and settings
- **First-boot account setup**: on a fresh ISO install the console prompts for timezone, username, full name, and password before greetd starts, so the login screen always has an account to show. The wizard never runs again once a user exists (rebases are no-ops)
- **greetd + dms-greeter** login screen that mirrors the DMS lock screen and picks up your theme and wallpaper
- **Kanagawa Dragon theme preset**: DMS ships with a custom Kanagawa Dragon color scheme, the Caracal Gruvbox wallpaper, dark GTK defaults, Papirus icons, and a Ghostty terminal that follows the shell theme
- **Audio-production stack**: Ardour 9, Qtractor, Carla, Hydrogen, QjackCtl, the JACK/PipeWire audio server, LSP/Calf/Guitarix/DISTRHO plugins, realtime/memlock tuning, and the Wine/Yabridge bridge for Windows VST plugins
- **Caracal audio tooling**: `caracal-audio-controller`, the Caracal Software Installer catalog, and the `ujust` DAW/audio/plugin recipes
- **DAW-friendly window rules**: windows of known DAWs (Ardour, REAPER, Renoise, Bitwig, Qtractor, Hydrogen, QjackCtl, Mixbus, Zrythm, Helio, Stargate) and Wine/Yabridge plugin windows open floating instead of tiling; Carla opens maximized. PipeWire realtime limits (rtprio 95, unlimited memlock) are preset for the `audio` group
- **Caracal branding**: distributor logo, wallpapers, Plymouth boot splash, EFI boot icon
- Same OGC/Bazzite kernel as the other Caracal images, plus flatpak + Flathub enabled system-wide

The Niri ISO is produced by the disk-build workflow (matrix `-niri` suffix).
Because livesys-scripts has no niri session, the installer's live desktop boots
the full KDE image while the installed system is Niri. You can also rebase onto
it from an existing bootc system:

```bash
bootc switch ghcr.io/caracal-dev/caracal-niri:latest
```

On first login, run `ujust first-run` to join the `audio`/`realtime` groups and
prepare the Wine/Yabridge plugin bridge.

---

## Installation

### Prerequisites

You will need a flash drive with at least 8GB of space. 16GB is best.

Caracal installer ISOs boot **UEFI only** — like Aurora's installer media,
they do not boot on legacy BIOS/CSM systems. Every UEFI-capable machine sold
in the last decade works; on machines that still offer CSM, leave it disabled.

ISO files can be downloaded from [our website](https://caracal-os.org/#install) for both AMD/Intel and NVIDIA images.

If the download stalls or is too slow, you can use something like [motrix](https://motrix.app/).

You will also need something to write the ISO to the flash drive (or you can use the dd command if you are already on Linux).

For this we recommend using one of the following:

- [Fedora Media Writer](https://github.com/FedoraQt/MediaWriter/releases/tag/5.3.1) is the best option for Windows, Mac, and Linux.
- [Rufus](https://rufus.ie/en/) for Windows.
- [Ventoy](https://www.ventoy.net/en/download.html) for Windows and Linux.

### Installation Steps

This guide assumes you are using Fedora Media Writer but it is basically the same for all the options mentioned above.

Writing to the flash drive

- Download the Image: Grab the latest early-access ISO matching your graphics hardware directly from the Caracal OS website.
- Launch the Tool: Open Fedora Media Writer.Select the File: Click on the option to Select .iso file and navigate to the Caracal ISO you just downloaded.
- Choose your USB: Insert an 8GB (or larger) USB flash drive and select it from the dropdown list.
- Write: Click Write. Note: This will erase all data currently on your USB drive. Wait for the tool to complete and verify the installation media.

Installing from the flash drive:

- Restart your PC: Leave the USB plugged in and reboot your computer.
- Open the Boot Menu: While your computer is turning on, continuously press the designated Boot Menu Key (commonly F12, F11, F8, or Esc, depending on your motherboard).
- Select USB: Use the arrow keys to highlight your USB flash drive and press Enter.
- Test: You will be greeted by the GRUB boot menu. Select the option to test or launch the Live Environment.

Navigating the installer:

- Launch Installer: Once loaded into the Live Environment, look for the installer shortcut (often titled Install to Hard Drive).
- Configure Settings: Follow the on-screen prompts to select your language, keyboard layout, and time zone.
- Partitioning: Navigate to the Installation Destination screen. Choose your primary hard drive. If you want a fresh system, select Automatic Partitioning and choose to Erase the entire disk.Begin Installation: Click Begin Installation. The system will take a few minutes to copy the Caracal image to your drive.
- Restart: Once it finishes, restart your computer, remove the USB flash drive when prompted, and boot into your fresh Caracal OS system.

### Post-installation

When you boot in for the first time, the Caracal Setup app will appear. Make sure you have a working internet connection and select 'Run' to configure your system.

## Rebasing from bootc-compatible image

### Prerequisites

- A machine running any bootc-compatible image (Bazzite, Bluefin, Aurora, or plain Fedora Atomic)
- A GitHub account (to pull the published image from GHCR)

### Switch to Caracal-OS

```bash
sudo bootc switch ghcr.io/caracal-dev/caracal:latest
```

For NVIDIA systems using Turing or newer GPUs, switch to the NVIDIA image instead:

```bash
sudo bootc switch ghcr.io/caracal-dev/caracal-nvidia:latest
```

For the Developer Experience image:

```bash
sudo bootc switch ghcr.io/caracal-dev/caracal-dx:latest
```

For the NVIDIA Developer Experience image:

```bash
sudo bootc switch ghcr.io/caracal-dev/caracal-dx-nvidia:latest
```

For the GNOME Developer Experience image:

```bash
sudo bootc switch ghcr.io/caracal-dev/caracal-gnome-dx:latest
```

For stage rigs that should boot to a stripped-down console-first Carla session:

```bash
sudo bootc switch ghcr.io/caracal-dev/caracal-stage:latest
```

Reboot to apply. On first login, run the guided setup:

```bash
ujust first-run
```

On the main image that recipe adds you to the `audio` and `realtime` groups, installs the shell extras, and sets up yabridge. On `caracal-stage` and `caracal-niri`, it runs a smaller audio-focused setup for the audio/realtime groups, Wine/Yabridge, and local plugin folders.

Or do the group step manually:

```bash
sudo usermod -aG audio,realtime $USER
```

Then reboot, or at minimum log out and back in, so the new group membership and session limits take effect.


### Secure Boot

Caracal ships pre-built kernel modules (NVIDIA, audio drivers, etc.) that are
signed with the [ublue-os/akmods](https://github.com/ublue-os/akmods) Machine
Owner Key (MOK). If Secure Boot is enabled in your UEFI firmware, the modules
will fail to load until you enroll the public key:

Installs from the Caracal ISO handle this for you: the installer queues the
key enrollment during installation (skipped automatically on Steam Deck,
which does not use Secure Boot). On the first reboot after installing, the
MOK Manager EFI application appears — select **Enroll MOK**, then
**Continue**, enter `universalblue` when prompted, and reboot again.

If you installed without the ISO (or the prompt never appeared), enroll the
key manually. On the first boot after installing or rebasing to Caracal, run:

```bash
mokutil --import /etc/pki/akmods/certs/akmods-ublue.der
```

The MOK enrollment password is **`universalblue`** (hardcoded across all
uBlue images). Reboot — the MOK Manager EFI application will appear. Select
**Enroll MOK**, then **Continue**, enter `universalblue` when prompted, and
reboot again.

If you get a black screen or the MOK manager does not appear automatically
after `mokutil`, tap **Enter** repeatedly during the reboot to catch the shim
bootloader prompt.

To verify the key was enrolled successfully after rebooting:

```bash
mokutil --list-enrolled | grep -q ublue && echo "Key enrolled" || echo "Key not found"
```

Once enrolled, the key persists across Caracal image updates.
---

## Building Locally

Requires [just](https://just.systems/) and Podman.

```bash
# Build the container image
just build

# Build the stage performance image
just build-stage

# Build the Developer Experience image
just build-dx

# Build the GNOME Developer Experience image
just build-gnome-dx

# Build the Niri + Dank Material Shell image
just build-niri

# Build the NVIDIA Developer Experience image
just build-dx-nvidia

# Build the installer ISO from the published image (UEFI boot, live ISO)
just build-iso

# Build the installer ISO from a locally rebuilt image
just rebuild-iso

# The ISO lands at output/bootiso/install.iso
```

See the [Justfile](./Justfile) for all available recipes.

---

## Contributing

Contributions are welcome and strongly encouraged.

Caracal is trying to cover a wide surface area: audio production workflows, realtime tuning, plugin compatibility, desktop integration, bootc/Fedora Atomic image building, and hardware-specific behavior across laptops, desktops, audio interfaces, GPUs, MIDI devices, and controllers. That is too much for one person to validate alone, so more contributors directly improves the project.

If you use Caracal and find a bug, regression, packaging issue, compatibility problem, or workflow rough edge, please open an issue. If you already know the fix, open a pull request.

Helpful contribution areas include:

- Testing on different hardware: laptops, desktops, AMD/NVIDIA/Intel graphics, USB audio interfaces, MIDI controllers, and unusual audio chipsets
- Verifying DAW and plugin compatibility across Ardour, Carla, Qtractor, REAPER, Renoise, Bitwig, Wine, and yabridge
- Improving the base image, installer, branding, first-run flow, and desktop integration
- Fixing packaging and build issues in the image, installer scripts, and `ujust` recipes
- Improving documentation for setup, troubleshooting, plugin paths, hardware quirks, and known-good workflows

Suggested contribution flow:

1. Fork the repo and create a branch for your change.
2. Build locally with `just build`, or use `just build-iso` if you want to test in a VM.
3. Make the smallest focused change you can.
4. Include clear reproduction steps, hardware details, logs, or screenshots when reporting or fixing a bug.
5. Open a pull request with a concise summary of what changed and how you tested it.

When filing compatibility reports, the most useful details are:

- Hardware model and CPU/GPU
- Audio interface or MIDI device
- Whether the issue is on bare metal or in a VM
- What DAW, plugin, or workflow was involved
- Exact steps to reproduce
- Relevant logs, terminal output, or screenshots

Even small contributions help. A tested fix, a better doc note, a hardware report, or a reproducible bug report all reduce the amount of guesswork and make Caracal more reliable for everyone.

---

## Bug Reports & Feature Requests

If you hit a bug, open a [GitHub issue](https://github.com/caracal-dev/caracal/issues/new/choose).

For bug reports, please include:

- What happened
- What you expected to happen
- Exact steps to reproduce it
- Your hardware model, CPU, GPU, and audio interface
- Whether the issue is on bare metal or in a VM
- Which DAW, plugin, or device was involved
- Logs, screenshots, or terminal output if you have them

If you want a new feature, improvement, or package added, open a [feature request](https://github.com/caracal-dev/caracal/issues/new/choose) and explain:

- The workflow or problem you are trying to solve
- Who the change helps
- What you want Caracal to do differently
- Whether there is an existing Linux package, plugin, or project we should integrate
- Any tradeoffs, risks, or compatibility concerns you already know about

---

## Image Verification

All published images are signed with [cosign](https://github.com/sigstore/cosign); the verification key ships in each image (`/etc/pki/containers/caracal.pub`) and as `cosign.pub` in this repo. Verify with:

```bash
cosign verify --key cosign.pub ghcr.io/caracal-dev/caracal:latest
```

### Updating an existing Caracal install (pre-titanoboa installer)

Systems installed before the titanoboa change deploy with the `ostree-image-signed` transport: bootc requires verified updates, but those images carried the stock Fedora `containers/policy.json`, whose `insecureAcceptAnything` default bootc refuses:

```text
error: Upgrading: Preparing import: Fetching manifest: containers-policy.json
       specifies a default of `insecureAcceptAnything`; refusing usage
```

That refusal is bootc working as intended — an enforced deployment must not accept unsigned images. Current images ship the fix in `/etc`, but a system that can't update can't receive it. Run the migration script once on the affected machine:

```bash
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/caracal-dev/caracal/main/build_files/signing/install-sigpolicy.sh)"
sudo bootc upgrade
```

The script writes the cosign key, the verification policy (`default: reject`, scoped to the published Caracal image repos), and the sigstore-attachment lookup config into `/etc` — matching what current images ship in `/etc`. After that, updates verify against the published key.

Installs since the titanoboa change pull with `--no-signature-verification`: routine updates need nothing extra. The shipped policy exists so enforcement can be re-enabled in the installer (`--enforce-container-sigpolicy`) whenever you want.

Note: the policy default is `reject`. Caracal repos scoped under `transports.docker` must verify against the shipped key; all other pulls are accepted as-is. So rebasing to other atomic images (Zirconium, Universal Blue, ...) or pulling from any registry works without touching the policy.

---

## Based On

- [Fedora Kinoite](https://fedoraproject.org/kinoite/) — KDE Plasma on Fedora Atomic
- [Universal Blue image-template](https://github.com/ublue-os/image-template)
- [Universal Blue akmods](https://github.com/ublue-os/akmods)

## Special Thanks to:

- Fedora Kinoite - The base this image is built on
- [Universal Blue](https://github.com/ublue-os) - for making this type of project possible
- [Bazzite](https://github.com/ublue-os/bazzite) - for the many performance enhancements and being an excellent source for complex configurations
- [Aurora](https://github.com/ublue-os/aurora) - for the system-scope Flathub + Bazaar preinstall setup and being an excellent source for simple configurations
- [Betterfox](https://github.com/yokoffing/Betterfox) - For the Waterfox default configs
- [FoxOne](https://github.com/Firnschnee/FoxOne) - For the sleek minimal Waterfox theme
