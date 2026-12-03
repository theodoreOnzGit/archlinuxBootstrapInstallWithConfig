#!/bin/bash

# System sleep management for Arch Linux.
#
# Useful for workstations with unreliable suspend/resume.
# Does not change NVMe APST, PCIe ASPM or kernel parameters.

function sleepDisable {
    echo ""
    echo "=== Disabling System Sleep ==="

    echo "Masking systemd sleep targets..."

    sudo systemctl mask \
        sleep.target \
        suspend.target \
        hibernate.target \
        hybrid-sleep.target \
        suspend-then-hibernate.target || return 1

    echo ""
    echo "Systemd-managed sleep operations disabled."
    echo "Normal shutdown, reboot and screen locking remain available."
    echo "Also configure KDE inactivity actions to Do Nothing."
}

echo ""
echo "sleepDisable --> masks systemd suspend, hibernate"
echo "and hybrid-sleep targets to prevent normal sleep requests"


function sleepVerify {
    echo ""
    echo "=== Sleep Configuration Diagnostics ==="

    echo ""
    echo "[1] Available suspend modes"
    cat /sys/power/mem_sleep

    echo ""
    echo "[2] Systemd sleep targets"

    systemctl is-enabled \
        sleep.target \
        suspend.target \
        hibernate.target \
        hybrid-sleep.target \
        suspend-then-hibernate.target

    echo ""
    echo "[3] Current boot"
    uptime

    echo ""
    echo "=== Diagnostics Complete ==="
}

echo ""
echo "sleepVerify --> displays available suspend modes"
echo "and reports whether systemd sleep targets are masked"


function sleepRestore {
    echo ""
    echo "=== Restoring System Sleep ==="

    sudo systemctl unmask \
        sleep.target \
        suspend.target \
        hibernate.target \
        hybrid-sleep.target \
        suspend-then-hibernate.target || return 1

    echo ""
    echo "Sleep targets unmasked."
    echo "Review KDE power-management settings separately."
}

echo ""
echo "sleepRestore --> removes systemd sleep masks"
echo "and restores the ability to request sleep"
