#!/usr/bin/env sh
# Resets the HDMI output on the NVIDIA card (card1-HDMI-A-1, seen by xrandr as
# HDMI-0/HDMI-1). Use when an HDMI monitor is plugged in but gets no picture or
# is not detected.
#
# This setup is PRIME output offload: the AMD iGPU (modesetting) is primary and
# NVIDIA-0 is the provider. The reset re-attaches that provider source, forces
# xrandr to re-probe connectors, then re-applies the HDMI output. Runs in the X
# session as your user; xrandr needs your DISPLAY, so do NOT run it with sudo.
set -eu

if [ -z "${DISPLAY:-}" ]; then
    echo "No DISPLAY set. Run this inside your X session, not over SSH/root." >&2
    exit 1
fi

# Re-attach the NVIDIA provider to the modesetting primary (lost provider source
# is a common cause of a dead external output).
xrandr --setprovideroutputsource modesetting NVIDIA-0 || true

# Forcing a query makes the X server re-probe all connectors.
xrandr -q >/dev/null

for out in HDMI-0 HDMI-1; do
    if xrandr -q | grep -q "^$out connected"; then
        echo "HDMI connected as $out; enabling..."
        xrandr --output "$out" --auto
        echo "Done."
        exit 0
    fi
done

echo "No HDMI output detected after re-probe. Check the cable/monitor." >&2
exit 1
