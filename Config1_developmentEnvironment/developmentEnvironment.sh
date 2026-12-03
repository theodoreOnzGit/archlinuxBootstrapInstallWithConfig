#!/bin/bash

# this file is meant to be sourced, and then you have many functions with
# which to install arch

# this installs grub on /mnt/boot
function webBrowsers {
	pacInstall firefox firefox-addons chromium
}

echo "webBroswers --> installs firefox addons and chromium"

function vimLikeWebBrowsers {
	paru -S vieb-bin
}

echo "vimLikeWebBrowsers --> uses paru to install vieb-bin"

function installVimPack {
	pacInstall neovim vim \
		ttf-iosevka-nerd \
		ttf-jetbrains-mono \
		ttf-nerd-fonts-symbols-mono \
		nerd-fonts
	#sudo pacman -Rcs vim-coverage-highlight
	installVimAURAddons
	# don't ever use syntastic for python, it lags like crazy
	sudo pacman -Rcs vim-syntastic
}


function installVimAURAddons {
	paru -S vim-gruvbox-git --needed \
		ttf-meslo-nerd-font-powerlevel10k --needed 
}

echo "installVimPack --> installs vim addons and neovim"

function installNeovimPack() {
	installVimPack
	# now xclip is used to communicate with
	# system clipboard in GUI interface
	# otherwise, you got to use tmux in
	# order to copy and paste
	pacInstall python-pynvim xclip
	#python3 -m pip install --user --upgrade pynvim
	mkdir -p ~/.config/nvim/
	cp -ar ./nvim_files/* ~/.config/nvim/.
}
echo "installNeovimPack --> installs neovim addons and neovim"

function installPythonPack {
	pacInstall python jupyter-notebook  \
		python-pip 

	paru -S nodejs-nodemon
}
echo "installPythonPack --> installs python and jupyter notebook"

function installPython2 (){
	git clone https://aur.archlinux.org/python2.git
	cd python2 && makepkg -si --nocheck
}

echo "installPython2 --> installs python2 via AUR manually"

function installVsCodeLatex {
	pacInstall code texlive biber texlab
}

echo "installVsCodeLatex --> installs vscode with texlive for latex-edits"

function installDotnetCore {
	pacInstall dotnet-runtime dotnet-sdk aspnet-runtime aspnet-targeting-pack

}
echo "installDotnetCore --> installs dotnet Core and asp dotnet core"


function bashAndZshAddons {
	pacInstall bash-completion htop ranger w3m elinks atool odt2txt ueberzug
	pacInstall lshw btop
	bashAndZshAddonsAUR
}
echo "bashAndZshAddons --> installs bunch of things useful for terminal"

function rustAndGoNavigationSuite {
	pacInstall fzf ripgrep exa bat
}
echo ""
echo "rustAndGoNavigationSuite --> installs rust and go tools for 
navigation, eg. fzf ripgrep, exa and bat"

function bashAndZshAddonsAUR {
	paru -S find-the-command --needed
	echo "source /usr/share/doc/find-the-command/ftc.zsh" >> ~/.zshrc
	sudo pacman -Fy
}

function flatpakInstall() {
	pacInstall flatpak
}

echo "flatpakInstall --> installs flatpak "

function dockerInstall() {
	pacInstall docker
	sudo systemctl enable docker --now

}
echo "dockerInstall --> install docker"

gpuTerminalInstall() {
	pacInstall alacritty kitty \
		tmux
}

echo "gpuTerminalInstall --> installs gpu accelerated terminals"
echo "as well as tmux"
echo " "

alacrittySetup() {
	rm -rf $HOME/.alacritty.toml
	cp ./alacritty.toml $HOME/.alacritty.toml
}

echo "alacrittySetup --> sets up alacritty using config file in"
echo "current folder"
echo "WARNING 1: will only work if "
echo "run from Config1_developmentEnvironment"
echo "WARNING 2: will delete current alacritty config file"
echo " "

# Check Alacritty installation, version, configuration and font.
# This function is read-only and does not modify the system.

function alacrittyVerify {
    echo ""
    echo "=== Alacritty Verification ==="

    echo ""
    echo "[1] Checking Alacritty installation..."
    if command -v alacritty >/dev/null 2>&1; then
        alacritty --version
    else
        echo "WARNING: Alacritty is not installed"
    fi

    echo ""
    echo "[2] Checking Alacritty configuration..."

    if [ -f "$HOME/.config/alacritty/alacritty.toml" ]; then
        echo "Found: ~/.config/alacritty/alacritty.toml"
    elif [ -f "$HOME/.alacritty.toml" ]; then
        echo "Found: ~/.alacritty.toml (legacy location)"
    else
        echo "WARNING: No Alacritty configuration found"
    fi

    echo ""
    echo "[3] Checking GoMono Nerd Font..."

    if command -v fc-match >/dev/null 2>&1; then
        fc-match "GoMono Nerd Font"
    else
        echo "WARNING: fontconfig is not installed"
    fi

    echo ""
    echo "[4] Checking desktop session..."
    echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}"

    echo ""
    echo "=== Verification Complete ==="
}

echo ""
echo "alacrittyVerify --> checks Alacritty installation, version,"
echo "configuration location, font selection and desktop session"

# Set Alacritty as the default terminal emulator in KDE Plasma.
#
# Uses kwriteconfig6 to update KDE configuration.
# Does not uninstall or modify Konsole.

function alacrittySetDefaultKDE {
    echo ""
    echo "=== Setting Alacritty as Default Terminal ==="

    if ! command -v alacritty >/dev/null 2>&1; then
        echo "ERROR: Alacritty is not installed"
        return 1
    fi

    if ! command -v kwriteconfig6 >/dev/null 2>&1; then
        echo "ERROR: kwriteconfig6 not found"
        echo "This function requires KDE Plasma 6"
        return 1
    fi

    echo ""
    echo "Setting KDE terminal application to Alacritty..."

    kwriteconfig6 \
        --file kdeglobals \
        --group General \
        --key TerminalApplication \
        alacritty

    kwriteconfig6 \
        --file kdeglobals \
        --group General \
        --key TerminalService \
        org.kde.alacritty.desktop

    echo ""
    echo "KDE terminal preference updated"
    echo "Some applications may require restarting"
    echo "If necessary, log out and log back in"
}

echo ""
echo "alacrittySetDefaultKDE --> configures KDE Plasma 6 to use"
echo "Alacritty as its preferred terminal emulator"

# Display terminal-related system information.
#
# Useful for debugging terminal, font and KDE configuration.
# Read-only.

function alacrittyShowStatus {
    echo ""
    echo "=== Terminal Environment Status ==="

    echo ""
    echo "[1] Current terminal type:"
    echo "TERM=${TERM:-unknown}"

    echo ""
    echo "[2] Desktop environment:"
    echo "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-unknown}"
    echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}"

    echo ""
    echo "[3] Installed terminal emulators:"

    for terminal in alacritty konsole kitty; do
        if command -v "$terminal" >/dev/null 2>&1; then
            echo "$terminal: $(command -v "$terminal")"
        else
            echo "$terminal: not installed"
        fi
    done

    echo ""
    echo "[4] KDE preferred terminal:"

    if command -v kreadconfig6 >/dev/null 2>&1; then
        kreadconfig6 \
            --file kdeglobals \
            --group General \
            --key TerminalApplication

        kreadconfig6 \
            --file kdeglobals \
            --group General \
            --key TerminalService
    else
        echo "kreadconfig6 unavailable"
    fi

    echo ""
    echo "[5] Available GoMono fonts:"

    if command -v fc-list >/dev/null 2>&1; then
        fc-list : family | sort -u | grep -i "GoMono" \
            || echo "GoMono font not found"
    else
        echo "fontconfig unavailable"
    fi

    echo ""
    echo "=== Status Complete ==="
}

echo ""
echo "alacrittyShowStatus --> displays terminal environment,"
echo "installed terminal emulators, KDE defaults and font diagnostics"

virtualMachineSetup2022() {
	sudo pacman -S iptables-nft
	pacInstall virt-manager qemu-desktop edk2-ovmf \
		dnsmasq libvirt
	pacInstall virtualbox virtualbox-guest-iso \
		virtualbox-guest-utils \
		virtualbox-host-modules-arch
	LC_ALL=C lscpu | grep Virtualization
	sudo systemctl enable libvirtd
	sudo systemctl start libvirtd
	sudo usermod -G libvirt -a $USER
	echo "remember to start a qemu user session in virt-manager"
	echo " "
	echo "also, if network inactive,"
	echo "sudo virsh net-start default"
	echo " "
}

echo "virtualMachineSetup2022 --> installs virt-manager and virtualBox"
echo " "

virtualOpenGL(){
	pacInstall virglrenderer
#https://bbs.archlinux.org/viewtopic.php?id=273546
}

opcuaCsharpPrereqs(){
	pacInstall openssl-1.0
}


rustSetup(){
	pacInstall rustup rust-analyzer mingw-w64
	rustup default stable
	cargo install cargo-watch bacon
}

echo "rustSetup --> installs rust, cargo and cross compilation"
echo " "

typstSetup(){
	rustSetup 
	pacInstall typst
}

echo "typstSetup --> installs typst, which is like latex but simplier
and more modern"
echo " "

xmlLSPSetupAUR(){
	pacInstall jre-openjdk
	paru -S lemminx
}

echo "xmlLSPSetupAUR --> installs xml language server protocol LSP"
echo " "


function aurSetupParu {
	git clone https://aur.archlinux.org/paru.git
	cd paru && makepkg -si && cd ..
}
echo "aurSetupParu --> sets up the paru aur helper"

paruConfig() {
	sudo nvim /etc/paru.conf
}

echo "paruConfig --> edits paru config file with nvim"


function pacInstall {
	sudo pacman -S $@ --needed --noconfirm
}


echo "pacInstall [packages] --> executes sudo pacman -S --needed --noconfirm"

# Configure Konsole with the same appearance as Alacritty.
#
# Theme: Gruvbox Dark
# Font: GoMono Nerd Font
# Font size: 14
#
# Uses official Arch repositories only.
# Backs up existing configuration files before replacing them.
# Does not change KDE's default terminal emulator.
#
# Usage:
#   konsoleSetup

function konsoleSetup {
    echo ""
    echo "=== Konsole Gruvbox Setup ==="

    # --------------------------------------------------
    # 1. Install Konsole
    # --------------------------------------------------

    echo ""
    echo "[1/6] Installing Konsole..."

    sudo pacman -S --needed konsole || return 1

    # --------------------------------------------------
    # 2. Check required font
    # --------------------------------------------------

    echo ""
    echo "[2/6] Checking GoMono Nerd Font..."

    if ! command -v fc-match >/dev/null 2>&1; then
        echo "ERROR: fontconfig is not installed"
        echo "Run your fontsInstall function first"
        return 1
    fi

    local font_family
    font_family="$(fc-match -f '%{family}\n' 'GoMono Nerd Font' | head -n 1)"

    if [[ "$font_family" != *"GoMono Nerd Font"* ]]; then
        echo "ERROR: GoMono Nerd Font not found"
        echo "Fontconfig selected: $font_family"
        echo "Run fontsInstall first"
        return 1
    fi

    echo "Found: $font_family"

    # --------------------------------------------------
    # 3. Create configuration directory
    # --------------------------------------------------

    echo ""
    echo "[3/6] Creating Konsole configuration directory..."

    local config_dir="$HOME/.local/share/konsole"
    local scheme_file="$config_dir/GruvboxDark.colorscheme"
    local profile_file="$config_dir/Gruvbox.profile"

    mkdir -p "$config_dir" || return 1

    # Back up existing files only if present.
    # Use a unique suffix to avoid overwriting backups.

    local timestamp
    timestamp="$(date +%Y%m%d-%H%M%S)-$$"

    for file in "$scheme_file" "$profile_file"; do
        if [ -f "$file" ]; then
            echo "Backing up: $file"
            cp "$file" "${file}.backup.${timestamp}" || return 1
        fi
    done

    # --------------------------------------------------
    # 4. Install Gruvbox Dark colour scheme
    # --------------------------------------------------

    echo ""
    echo "[4/6] Installing Gruvbox Dark colour scheme..."

    cat > "$scheme_file" <<'EOF'
[General]
Description=Gruvbox Dark
Opacity=1

[Background]
Color=40,40,40

[BackgroundIntense]
Color=50,48,47

[Foreground]
Color=235,219,178

[ForegroundIntense]
Color=251,241,199

[Color0]
Color=40,40,40

[Color0Intense]
Color=146,131,116

[Color1]
Color=204,36,29

[Color1Intense]
Color=251,73,52

[Color2]
Color=152,151,26

[Color2Intense]
Color=184,187,38

[Color3]
Color=215,153,33

[Color3Intense]
Color=250,189,47

[Color4]
Color=69,133,136

[Color4Intense]
Color=131,165,152

[Color5]
Color=177,98,134

[Color5Intense]
Color=211,134,155

[Color6]
Color=104,157,106

[Color6Intense]
Color=142,192,124

[Color7]
Color=168,153,132

[Color7Intense]
Color=235,219,178
EOF

    echo "Installed: $scheme_file"

    # --------------------------------------------------
    # 5. Create Konsole profile
    # --------------------------------------------------

    echo ""
    echo "[5/6] Configuring GoMono Nerd Font and profile..."

    cat > "$profile_file" <<'EOF'
[General]
Name=Gruvbox
Parent=FALLBACK/

[Appearance]
ColorScheme=GruvboxDark
Font=GoMono Nerd Font,14,-1,5,50,0,0,0,0,0
EOF

    echo "Installed: $profile_file"

    # --------------------------------------------------
    # 6. Set Konsole default profile
    # --------------------------------------------------

    echo ""
    echo "[6/6] Setting Konsole default profile..."

    if ! command -v kwriteconfig6 >/dev/null 2>&1; then
        echo "ERROR: kwriteconfig6 not found"
        echo "Profile installed, but default not changed"
        return 1
    fi

    # Save the previous default for easy recovery.
    if command -v kreadconfig6 >/dev/null 2>&1; then
        local previous_profile
        previous_profile="$(kreadconfig6 \
            --file konsolerc \
            --group "Desktop Entry" \
            --key DefaultProfile)"

        echo "Previous default: ${previous_profile:-unset}"
    fi

    kwriteconfig6 \
        --file konsolerc \
        --group "Desktop Entry" \
        --key DefaultProfile \
        Gruvbox.profile || return 1

    # --------------------------------------------------
    # Verification
    # --------------------------------------------------

    echo ""
    echo "=== Verification ==="

    if [ -f "$scheme_file" ] && [ -f "$profile_file" ]; then
        echo "PASS: Gruvbox theme and profile installed"
    else
        echo "FAIL: Konsole configuration files missing"
        return 1
    fi

    local active_profile
    active_profile="$(kreadconfig6 \
        --file konsolerc \
        --group "Desktop Entry" \
        --key DefaultProfile)"

    echo "Default profile: $active_profile"

    if [ "$active_profile" != "Gruvbox.profile" ]; then
        echo "FAIL: Default profile was not applied"
        return 1
    fi

    echo ""
    echo "=== Konsole Setup Complete ==="
    echo "Theme: Gruvbox Dark"
    echo "Font: GoMono Nerd Font"
    echo "Font size: 14"
    echo ""
    echo "Restart Konsole to apply the configuration"
    echo "Alacritty remains KDE's default terminal"
}

echo ""
echo "konsoleSetup --> installs and configures Konsole with"
echo "Gruvbox Dark and GoMono Nerd Font size 14"
echo "Creates a Konsole profile, sets it as default,"
echo "backs up existing files and verifies the installation"
echo "Uses official Arch pacman repositories only"
