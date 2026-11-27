#!/bin/bash
# Resets all xHCI USB host controllers by unbinding and rebinding them from the
# xhci_hcd driver, which re-enumerates every USB port. Use when a device
# (e.g. a mouse) stops working after unplug/replug and the port won't recover.
#
# Blast radius: every USB device drops for ~1-2s and re-enumerates. The internal
# keyboard (PS/2) and touchpad (i2c-HID) are NOT on USB, so you keep control of
# the laptop. Do not run this while writing to an external USB drive.
set -euo pipefail

DRIVER="/sys/bus/pci/drivers/xhci_hcd"

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

# Collect controller addresses first; the driver symlinks vanish on unbind.
mapfile -t controllers < <(for d in "$DRIVER"/0000:*; do basename "$d"; done)

if [[ ${#controllers[@]} -eq 0 ]]; then
    echo "No xhci_hcd controllers found." >&2
    exit 1
fi

for bdf in "${controllers[@]}"; do
    echo "Resetting USB controller $bdf..."
    echo "$bdf" > "$DRIVER/unbind"
    sleep 1
    echo "$bdf" > "$DRIVER/bind"
    sleep 1
done

echo "Done. Re-enumerated controllers: ${controllers[*]}"
