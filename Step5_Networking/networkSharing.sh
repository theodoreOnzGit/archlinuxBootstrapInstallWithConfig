#!/bin/bash

# NetworkManager Ethernet internet sharing.
# Vanilla Arch Linux, official packages only.
#
# Usage:
#   source networkSharing.sh
#   networkSharingSetup enp0s20f0u8
#   networkSharingVerify enp0s20f0u8
#
# Does not modify the NUS-facing Ethernet profile.

function networkSharingSetup {
    local iface="${1:-}"

    echo ""
    echo "=== NetworkManager Internet Sharing Setup ==="

    if [ -z "$iface" ]; then
        echo "ERROR: Specify the downstream Ethernet interface."
        echo "Usage: networkSharingSetup <interface>"
        return 1
    fi

    if ! nmcli -t -f DEVICE device status |
        grep -Fxq "$iface"; then
        echo "ERROR: Interface $iface not found."
        return 1
    fi

    if ! command -v dnsmasq >/dev/null 2>&1; then
        echo "Installing dnsmasq from pacman..."
        sudo pacman -S --needed dnsmasq || return 1
    fi

    if nmcli -g GENERAL.STATE device show "$iface" |
        grep -q 'connected'; then
        echo "WARNING: $iface is already connected."
        echo "Changing its profile may interrupt connectivity."
    fi

    if nmcli connection show "Windows-Shared" >/dev/null 2>&1; then
        echo "Windows-Shared already exists."
        echo "Leaving existing profile unchanged."
        return 0
    fi

    echo "Creating NetworkManager shared connection..."

    nmcli connection add \
        type ethernet \
        ifname "$iface" \
        con-name "Windows-Shared" \
        ipv4.method shared \
        ipv4.addresses 10.42.0.1/24 \
        ipv6.method disabled || return 1

    echo ""
    echo "Profile created."
    echo "Activate with:"
    echo "nmcli connection up Windows-Shared"
    echo ""
    echo "Windows should obtain its IP and DNS via DHCP."
}

echo ""
echo "networkSharingSetup [interface] --> creates a"
echo "NetworkManager shared Ethernet profile using"
echo "10.42.0.1/24 without modifying the upstream network"


# Read-only diagnostics for the shared connection.

function networkSharingVerify {
    local iface="${1:-enp0s20f0u8}"

    echo ""
    echo "=== Internet Sharing Diagnostics ==="

    echo ""
    echo "[1] Interface address"
    ip -4 addr show dev "$iface"

    echo ""
    echo "[2] NetworkManager shared profile"
    nmcli -f ipv4.method,ipv4.addresses \
        connection show "Windows-Shared"

    echo ""
    echo "[3] IPv4 forwarding"
    sysctl net.ipv4.ip_forward

    echo ""
    echo "[4] NetworkManager status"
    systemctl is-active NetworkManager

    echo ""
    echo "[5] Routing table"
    ip -4 route

    echo ""
    echo "=== Diagnostics Complete ==="
    echo "Check connectivity from Windows separately."
}

echo ""
echo "networkSharingVerify [interface] --> inspects"
echo "shared Ethernet addressing, forwarding and routing"
echo "without changing network configuration"
