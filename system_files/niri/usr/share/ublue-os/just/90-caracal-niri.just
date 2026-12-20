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
