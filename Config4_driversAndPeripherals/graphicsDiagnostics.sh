#!/bin/bash

# Graphics diagnostics for vanilla Arch Linux.
#
# Designed for KDE Plasma, Wayland, XWayland and
# Nouveau/Mesa troubleshooting.
#
# Read-only diagnostics.
# Does not install or modify graphics drivers.
#
# Usage:
#   source graphicsDiagnostics.sh
#   graphicsDiagnose
#   graphicsBrowserBackends
#   graphicsKernelErrors

function graphicsDiagnose {
    echo ""
    echo "=== Graphics Diagnostics ==="

    echo ""
    echo "[1] Desktop environment"

    echo "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-unknown}"
    echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}"
    echo "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset}"
    echo "DISPLAY=${DISPLAY:-unset}"

    echo ""
    echo "[2] Graphics hardware and kernel drivers"

    if command -v lspci >/dev/null 2>&1; then
        lspci -nnk |
            grep -A 4 -Ei \
                'VGA compatible controller|3D controller|Display controller'
    else
        echo "lspci unavailable."
        echo "Install pciutils from pacman."
    fi

    echo ""
    echo "[3] Loaded graphics kernel modules"

    lsmod |
        grep -E '^(nouveau|nvidia|amdgpu|i915|xe) ' ||
        echo "No matching graphics modules found."

    echo ""
    echo "[4] OpenGL renderer"

    if command -v glxinfo >/dev/null 2>&1; then
        glxinfo -B |
            grep -E \
                'OpenGL vendor|OpenGL renderer|OpenGL version'
    else
        echo "glxinfo unavailable."
        echo "Install mesa-utils from pacman."
    fi

    echo ""
    echo "[5] Vulkan devices"

    if command -v vulkaninfo >/dev/null 2>&1; then
        vulkaninfo --summary |
            grep -E 'deviceName|driverName|driverInfo'
    else
        echo "vulkaninfo unavailable."
        echo "Install vulkan-tools from pacman."
    fi

    echo ""
    echo "[6] Installed graphics packages"

    pacman -Q \
        mesa \
        libdrm \
        xorg-xwayland \
        vulkan-nouveau \
        2>/dev/null || true

    echo ""
    echo "=== Graphics Diagnostics Complete ==="
}

echo ""
echo "graphicsDiagnose --> displays GPU hardware, loaded"
echo "drivers, OpenGL/Vulkan renderers, desktop session"
echo "and installed graphics packages"


# Inspect whether Firefox and Chromium are running
# with explicit Wayland or X11 backend settings.
#
# This does not prove the backend actually selected.
# Firefox about:support and Chromium chrome://version
# remain the authoritative application-level checks.

function graphicsBrowserBackends {
    echo ""
    echo "=== Browser Backend Diagnostics ==="

    echo ""
    echo "[1] Firefox processes"

    pgrep -af firefox || echo "Firefox not running."

    echo ""
    echo "[2] Chromium processes"

    pgrep -af chromium || echo "Chromium not running."

    echo ""
    echo "[3] Firefox launcher overrides"

    local firefox_desktop="$HOME/.local/share/applications/firefox.desktop"

    if [ -f "$firefox_desktop" ]; then
        grep '^Exec=' "$firefox_desktop"
    else
        echo "No user-specific Firefox launcher found."
    fi

    echo ""
    echo "[4] Chromium launcher overrides"

    local chromium_desktop="$HOME/.local/share/applications/chromium.desktop"

    if [ -f "$chromium_desktop" ]; then
        grep '^Exec=' "$chromium_desktop"
    else
        echo "No user-specific Chromium launcher found."
    fi

    echo ""
    echo "=== Browser Diagnostics Complete ==="
    echo ""
    echo "Firefox backend verification:"
    echo "Open about:support and inspect Window Protocol."
    echo ""
    echo "Chromium backend verification:"
    echo "Open chrome://version and inspect Command Line."
}

echo ""
echo "graphicsBrowserBackends --> inspects Firefox and"
echo "Chromium processes and desktop launcher overrides"
echo "without modifying browser configurations"


# Inspect graphics-related kernel errors.
# Useful for Nouveau, PCIe and DRM troubleshooting.

function graphicsKernelErrors {
    echo ""
    echo "=== Graphics Kernel Diagnostics ==="

    echo ""
    echo "[1] Current boot graphics messages"

    sudo journalctl -k -b --no-pager |
        grep -Ei \
            'nouveau|nvidia|drm|gpu fault|pcie.*error' |
        tail -n 100

    echo ""
    echo "[2] KWin Wayland messages"

    journalctl --user -b \
        -u plasma-kwin_wayland \
        --no-pager |
        tail -n 100

    echo ""
    echo "=== Graphics Kernel Diagnostics Complete ==="
}

echo ""
echo "graphicsKernelErrors --> displays recent Nouveau,"
echo "DRM, PCIe and KWin Wayland diagnostic messages"
