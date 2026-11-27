#!/bin/bash
# Recovers the Intel AX200 Bluetooth after suspend/resume.
#
# Root cause: after resume the AX200's Bluetooth USB function (8087:0029) drops
# off its USB bus and never re-enumerates, so no hci device appears (Wi-Fi, on
# the same card, keeps working). Reloading btusb alone cannot help because there
# is no USB device on the bus to bind. The fix is to reset the host controller
# that carries the BT function (unbind + rebind from xhci_hcd), which re-scans
# its bus; btusb then binds the Bluetooth function automatically.
#
# XHCI is the PCI address of that controller. The BT enumerates at boot as
# "usb 3-4: idVendor=8087" (bus 3), which belongs to AMD controller 0000:06:00.3.
# Find the bus with:  journalctl -k -b | grep -i '8087'   (usb N-x => bus N)
# then map bus N to its controller: readlink /sys/bus/usb/devices/usbN
# The external mouse/keyboard are on 0000:06:00.4, so this reset leaves them
# alone; only devices on 06:00.3 drop briefly.
set -euo pipefail

XHCI="0000:06:00.3"
DRIVER="/sys/bus/pci/drivers/xhci_hcd"

if [[ $EUID -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

has_hci() { compgen -G "/sys/class/bluetooth/hci*" >/dev/null; }

wait_hci() {
    for _ in {1..20}; do
        has_hci && return 0
        sleep 0.5
    done
    return 1
}

if [[ ! -e "$DRIVER/$XHCI" ]]; then
    echo "xHCI controller $XHCI not bound to xhci_hcd; check the PCI address." >&2
    exit 1
fi

echo "Resetting xHCI controller $XHCI..."
echo "$XHCI" > "$DRIVER/unbind"
sleep 2
echo "$XHCI" > "$DRIVER/bind"
sleep 2

echo "Clearing any Bluetooth rfkill soft block..."
rfkill unblock bluetooth || true

if ! wait_hci; then
    echo "Controller reset did not restore Bluetooth; trying btusb reload..." >&2
    modprobe -r btusb
    sleep 1
    modprobe btusb
    wait_hci || true
fi

echo "Restarting bluetooth.service..."
systemctl restart bluetooth

if has_hci; then
    echo "Controller back: $(ls /sys/class/bluetooth/)"
    exit 0
fi

echo "No hci device after reset. Check: journalctl -k -b | grep -i 'xhci\\|bluetooth'" >&2
exit 1
