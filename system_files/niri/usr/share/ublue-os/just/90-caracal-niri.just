# Caracal Niri bridge helpers.
#
# first-run, setup-audio/update-audio, carla-connect and route-plugins come from
# the shared 60-caracal-firstrun.just recipe file imported by 60-custom.just.

yabridge-sync:
    yabridgectl sync

yabridge-setup:
    #!/usr/bin/env bash
    set -euo pipefail

    wine_loader=""
    for loader in wine wine64 /usr/bin/wine /usr/bin/wine64 /usr/sbin/wine /usr/sbin/wine64 /opt/wine-tkg/bin/wine /opt/wine-tkg/bin/wine64; do
        if command -v "$loader" &>/dev/null; then
            wine_loader="$(command -v "$loader")"
            break
        elif [[ -x "$loader" ]]; then
            wine_loader="$loader"
            break
        fi
    done

    wine_boot=""
    for boot in wineboot /usr/bin/wineboot /usr/sbin/wineboot /opt/wine-tkg/bin/wineboot; do
        if command -v "$boot" &>/dev/null; then
            wine_boot="$(command -v "$boot")"
            break
        elif [[ -x "$boot" ]]; then
            wine_boot="$boot"
            break
        fi
    done

    if [[ -z "${wine_loader}" || -z "${wine_boot}" ]]; then
        echo "Wine loader or wineboot not found." >&2
        rpm -q wine wine-core wine-common yabridge winetricks 2>/dev/null || true
        exit 1
    fi

    source /usr/share/caracal/version-pins
    export WINELOADER="${wine_loader}"
    wine_version="$("$WINELOADER" --version 2>/dev/null || true)"
    if [[ "${wine_version}" != wine-${WINE_VERSION}* ]]; then
        echo "Expected Patrickl's wine-staging-dev Wine ${WINE_VERSION} stack, got '${wine_version:-unknown}'." >&2
        exit 1
    fi

    "$wine_boot" -u
    vst3_dir="$HOME/.wine/drive_c/Program Files/Common Files/VST3"
    mkdir -p "$vst3_dir"
    yabridgectl add "$vst3_dir"
    yabridgectl sync

# Recover the headphone jack when WirePlumber keeps restoring a speaker-only
# profile. Removes a stale ~/.local/state/wireplumber/default-profile and
# restarts WirePlumber. Run with 'dry-run' to inspect without changing anything.
[group("audio")]
niri-headphone-fix ACTION="":
    #!/usr/bin/env bash
    set -euo pipefail

    if [[ $(id -u) -eq 0 ]]; then
        echo "Please run 'ujust niri-headphone-fix' as your regular user, not root."
        exit 1
    fi

    state="${XDG_STATE_HOME:-$HOME/.local/state}/wireplumber/default-profile"
    apply=true
    case "{{ ACTION }}" in
        dry-run|--dry-run) apply=false ;;
        ""|apply|--apply) ;;
        help|--help)
            echo "Usage: ujust niri-headphone-fix [dry-run]"
            echo "  (no argument)  Remove stale stored profile and restart WirePlumber"
            echo "  dry-run        Show the stored profile and stale profile detection only"
            exit 0
            ;;
        *)
            echo "Unknown option: {{ ACTION }}" >&2
            echo "Run 'ujust niri-headphone-fix help' for usage." >&2
            exit 1
            ;;
    esac

    if [[ ! -f "$state" ]]; then
        echo "No stored WirePlumber profile at $state; nothing to do."
        exit 0
    fi

    echo "Stored profile overrides in $state:"
    cat "$state"
    echo
    echo "Current card profile(s):"
    pactl list cards | grep -E '^[[:space:]]*(Name:|Active Profile:)' || true
    echo

    stale=false
    while IFS='=' read -r card stored; do
        [[ "$card" == alsa_card.* && -n "$stored" ]] || continue
        if ! grep -Eq 'Headphone' <<<"$stored" &&
           pactl list cards | grep -Eq "^[[:space:]]*HiFi.*Headphone.*available: yes"; then
            echo "Stale stored profile for $card: $stored"
            stale=true
        fi
    done < <(grep -E '^alsa_card\.' "$state" || true)

    if ! $stale; then
        echo "No stale speaker-only profile detected."
        exit 0
    fi

    if ! $apply; then
        echo
        echo "Dry run. Re-run 'ujust niri-headphone-fix' to back up the state file, remove it, and restart WirePlumber."
        exit 1
    fi

    backup="$state.bak.$(date +%Y%m%d-%H%M%S)"
    cp -a "$state" "$backup"
    rm -f "$state"
    systemctl --user restart wireplumber.service
    echo
    echo "Removed $state (backup: $backup) and restarted WirePlumber."
    pactl list cards | grep -E '^[[:space:]]*(Name:|Active Profile:)' || true
    echo "With headphones plugged in, the active profile should now include Headphones."
