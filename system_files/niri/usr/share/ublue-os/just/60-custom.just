# Caracal OS ujust recipes for the Niri image.
#
# The audio-production and first-run recipes are shared with the other Caracal
# images; the Niri-specific file adds bridge helpers.
import "/usr/share/ublue-os/just/10-caracal-helper.just"
import "/usr/share/ublue-os/just/60-caracal-firstrun.just"
import "/usr/share/ublue-os/just/80-caracal-daw.just"
import "/usr/share/ublue-os/just/83-caracal-audio.just"
import "/usr/share/ublue-os/just/85-caracal-plugins.just"
import "/usr/share/ublue-os/just/90-caracal-niri.just"
