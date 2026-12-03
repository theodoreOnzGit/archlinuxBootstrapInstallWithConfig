#!/bin/bash

# NetworkManager 802.1X diagnostics.
#
# Target: vanilla Arch Linux with NetworkManager.
# Read-only: does not create, delete or modify profiles.
#
# Never use --show-secrets when collecting diagnostics.
#
# Usage:
#   source network8021x.sh
#   network8021xDiagnose "Wired connection 2"
#   network8021xListProfiles

function network8021xListProfiles {
    echo ""
    echo "=== NetworkManager Connection Profiles ==="

    if ! command -v nmcli >/dev/null 2>&1; then
        echo "ERROR: NetworkManager CLI not installed."
        return 1
    fi

    echo ""
    echo "[1] Active connections"
    nmcli connection show --active

    echo ""
    echo "[2] All saved connections"
    nmcli connection show

    echo ""
    echo "=== Profile Listing Complete ==="
}

echo ""
echo "network8021xListProfiles --> lists active and saved"
echo "NetworkManager profiles without displaying secrets"


function network8021xDiagnose {
    local profile="${1:-}"

    echo ""
    echo "=== NetworkManager 802.1X Diagnostics ==="

    if [ -z "$profile" ]; then
        echo "ERROR: Specify a connection profile."
        echo 'Usage: network8021xDiagnose "Wired connection 2"'
        return 1
    fi

    if ! command -v nmcli >/dev/null 2>&1; then
        echo "ERROR: nmcli not installed."
        return 1
    fi

    if ! nmcli connection show "$profile" >/dev/null 2>&1; then
        echo "ERROR: Profile not found: $profile"
        return 1
    fi

    echo ""
    echo "[1] Connection identity"
    nmcli -f \
        connection.id,connection.type,connection.interface-name \
        connection show "$profile"

    echo ""
    echo "[2] EAP authentication method"
    nmcli -f 802-1x.eap \
        connection show "$profile"

    echo ""
    echo "[3] Inner authentication"
    nmcli -f 802-1x.phase2-auth \
        connection show "$profile"

    echo ""
    echo "[4] Certificate configuration"
    nmcli -f \
        802-1x.ca-cert,802-1x.system-ca-certs \
        connection show "$profile"

    echo ""
    echo "[5] Authentication server domain validation"
    nmcli -f \
        802-1x.domain-suffix-match,802-1x.domain-match \
        connection show "$profile"

    echo ""
    echo "[6] PEAP version"
    nmcli -f 802-1x.phase1-peapver \
        connection show "$profile"

    echo ""
    echo "[7] Active connection state"
    nmcli connection show --active |
        grep -F "$profile" ||
        echo "Profile is not currently active."

    echo ""
    echo "=== 802.1X Diagnostics Complete ==="
    echo "No passwords or private keys were requested."
    echo "No network configuration was modified."
}

echo ""
echo "network8021xDiagnose [profile] --> inspects PEAP/EAP,"
echo "inner authentication, CA certificates and server"
echo "domain validation without displaying credentials"
