#!/bin/bash

# OpenSSH server management.
#
# Target: vanilla Arch Linux.
# Official pacman packages only.
#
# Uses a minimal sshd_config.d drop-in.
# Does not overwrite /etc/ssh/sshd_config.
#
# Usage:
#   source sshSetup.sh
#   sshInstall
#   sshVerify
#   sshRestrictToPrivate 10.42.0.1

function sshInstall {
    echo ""
    echo "=== Installing OpenSSH Server ==="

    echo ""
    echo "[1] Installing OpenSSH"
    sudo pacman -S --needed openssh || return 1

    echo ""
    echo "[2] Enabling SSH service"
    sudo systemctl enable --now sshd || return 1

    echo ""
    echo "[3] Checking service"
    systemctl is-active sshd || return 1

    echo ""
    echo "OpenSSH server installed and started."
}

echo ""
echo "sshInstall --> installs OpenSSH using pacman,"
echo "enables sshd at boot and starts the service"


function sshVerify {
    echo ""
    echo "=== OpenSSH Diagnostics ==="

    echo ""
    echo "[1] OpenSSH version"
    ssh -V 2>&1

    echo ""
    echo "[2] SSH service status"
    systemctl is-active sshd

    echo ""
    echo "[3] Listening sockets"
    sudo ss -lntp '( sport = :22 )'

    echo ""
    echo "[4] ED25519 host-key fingerprint"

    if [ -f /etc/ssh/ssh_host_ed25519_key.pub ]; then
        ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
    else
        echo "WARNING: ED25519 host key not found."
    fi

    echo ""
    echo "[5] Effective SSH configuration"

    sudo sshd -T |
        grep -E '^(port|listenaddress|permitrootlogin|passwordauthentication|pubkeyauthentication) '

    echo ""
    echo "=== SSH Diagnostics Complete ==="
}

echo ""
echo "sshVerify --> checks OpenSSH version, service,"
echo "listening addresses, host-key fingerprint and"
echo "effective authentication settings"


# Restrict SSH to one local IPv4 address.
#
# WARNING:
# - Run from a local console.
# - Confirm the address is assigned to this machine.
# - Existing remote SSH access may be interrupted.
#
# The function refuses to overwrite an existing drop-in.

function sshRestrictToPrivate {
    local address="${1:-}"
    local config="/etc/ssh/sshd_config.d/90-local-listen.conf"
    local tmp

    echo ""
    echo "=== Restricting SSH Listening Address ==="

    if [ -z "$address" ]; then
        echo "ERROR: Specify the private IPv4 address."
        echo "Usage: sshRestrictToPrivate 10.42.0.1"
        return 1
    fi

    if ! [[ "$address" =~ ^10\.42\.0\.[0-9]{1,3}$ ]]; then
        echo "ERROR: Expected a 10.42.0.x address."
        echo "This guard is specific to your private LAN."
        return 1
    fi

    if ! ip -4 -o addr show |
        grep -Fq "inet $address/"; then
        echo "ERROR: Address is not assigned locally."
        return 1
    fi

    if sudo test -e "$config"; then
        echo "ERROR: Configuration already exists:"
        echo "$config"
        echo "Inspect it before making changes."
        return 1
    fi

    echo ""
    echo "Creating SSH configuration drop-in..."

    tmp="$(mktemp)" || return 1

    printf 'ListenAddress %s\n' "$address" > "$tmp"

    sudo install -Dm644 "$tmp" "$config" || {
        rm -f "$tmp"
        return 1
    }

    rm -f "$tmp"

    echo ""
    echo "Validating SSH configuration..."

    if ! sudo sshd -t; then
        echo "ERROR: SSH configuration validation failed."
        sudo rm -f "$config"
        return 1
    fi

    echo ""
    echo "Configuration validated."
    echo "Restarting sshd..."

    if ! sudo systemctl restart sshd; then
        echo "ERROR: sshd restart failed."
        sudo rm -f "$config"
        sudo systemctl restart sshd
        return 1
    fi

    echo ""
    echo "SSH is configured to listen on $address."
    echo "Verify with: sshVerify"
}

echo ""
echo "sshRestrictToPrivate [address] --> restricts sshd"
echo "to the specified private 10.42.0.x address"
echo "using a validated configuration drop-in"
echo "WARNING: Run locally, not through SSH"


function sshRestoreListening {
    local config="/etc/ssh/sshd_config.d/90-local-listen.conf"

    echo ""
    echo "=== Restoring Default SSH Listening Configuration ==="

    if ! sudo test -f "$config"; then
        echo "No custom listening configuration found."
        return 0
    fi

    sudo rm -f "$config" || return 1
    sudo sshd -t || return 1
    sudo systemctl restart sshd || return 1

    echo ""
    echo "Custom ListenAddress removed."
    echo "SSH now follows the remaining sshd configuration."
}

echo ""
echo "sshRestoreListening --> removes the custom SSH"
echo "ListenAddress drop-in and restarts sshd"
