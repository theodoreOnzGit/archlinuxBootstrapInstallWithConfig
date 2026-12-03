#!/bin/bash

# Read-only storage diagnostics.
#
# Requires btrfs-progs and smartmontools.
# No filesystem repairs, scrub or balance operations.

function storageDiagnose {
    echo ""
    echo "=== Storage Diagnostics ==="

    echo ""
    echo "[1] Block devices"
    lsblk -o NAME,SIZE,MODEL,FSTYPE,MOUNTPOINTS

    echo ""
    echo "[2] Root filesystem"
    findmnt /

    echo ""
    echo "[3] Btrfs device statistics"

    if command -v btrfs >/dev/null 2>&1; then
        sudo btrfs device stats /
    else
        echo "btrfs-progs not installed."
    fi

    echo ""
    echo "[4] Kernel storage errors (current boot)"

    sudo journalctl -k -b --no-pager |
        grep -Ei 'nvme|btrfs.*(error|warn)|I/O error|pciehp.*Power fault' |
        tail -n 100

    echo ""
    echo "=== Diagnostics Complete ==="
}

echo ""
echo "storageDiagnose --> reports block devices, Btrfs"
echo "statistics and recent kernel storage messages"


function storageNvmeHealth {
    local device="${1:-/dev/nvme0n1}"

    echo ""
    echo "=== NVMe SMART Health ==="
    echo "Device: $device"

    if ! command -v smartctl >/dev/null 2>&1; then
        echo "ERROR: smartmontools not installed."
        echo "Install with: sudo pacman -S smartmontools"
        return 1
    fi

    sudo smartctl -a "$device"
}

echo ""
echo "storageNvmeHealth [device] --> displays NVMe SMART"
echo "health, media errors, power cycles and unsafe shutdowns"
echo "Defaults to /dev/nvme0n1"
