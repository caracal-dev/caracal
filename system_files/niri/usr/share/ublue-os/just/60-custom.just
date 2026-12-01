# Caracal OS ujust recipes for the Niri image.
#
# The audio-production recipes are shared with the other Caracal images; the
# Niri-specific file adds an audio-focused first-run (this minimal base has no
# Homebrew/shell setup to run).
import "/usr/share/ublue-os/just/10-caracal-helper.just"
import "/usr/share/ublue-os/just/80-caracal-daw.just"
import "/usr/share/ublue-os/just/83-caracal-audio.just"
import "/usr/share/ublue-os/just/85-caracal-plugins.just"
import "/usr/share/ublue-os/just/90-caracal-niri.just"
