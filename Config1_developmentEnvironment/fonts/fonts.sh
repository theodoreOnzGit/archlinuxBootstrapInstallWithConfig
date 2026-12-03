#!/usr/bin/env bash
# Arch Linux font management: source this file, then call individual functions.
# Diagnostics do not modify system state. Installation uses official pacman repos.

FONT_PACKAGES=(
  ttf-iosevka-nerd
  ttf-jetbrains-mono-nerd
  ttf-go-nerd
  ttf-meslo-nerd
  ttf-nerd-fonts-symbols-mono
)
FONT_FAMILIES=(
  'Iosevka Nerd Font'
  'JetBrainsMono Nerd Font'
  'GoMono Nerd Font'
  'MesloLGS Nerd Font'
)

fontsRequireCommand() {
  command -v "$1" >/dev/null 2>&1 || {
    printf 'Missing command: %s\n' "$1" >&2
    return 1
  }
}

fontsInstall() {
  echo "fontsInstall --> checking official pacman package availability"
  fontsRequireCommand pacman || return 1
  local package
  local -a available=() missing=()
  for package in "${FONT_PACKAGES[@]}"; do
    if pacman -Si "$package" >/dev/null 2>&1; then
      available+=("$package")
    else
      missing+=("$package")
    fi
  done
  if ((${#missing[@]})); then
    printf 'Packages not found in enabled repositories or locally installed:\n' >&2
    printf '  %s\n' "${missing[@]}" >&2
    printf 'Check with: pacman -Ss nerd-font\n' >&2
    return 1
  fi
  echo "fontsInstall --> installing preferred Nerd Fonts with pacman --needed"
  sudo pacman -S --needed "${available[@]}"
}

fontsRefreshCache() {
  echo "fontsRefreshCache --> rebuilding Fontconfig cache"
  fontsRequireCommand fc-cache || return 1
  fc-cache -fv
}

fontsListInstalled() {
  echo "fontsListInstalled --> listing all installed font families"
  fontsRequireCommand fc-list || return 1
  fc-list : family | sort -u
}

fontsCheckPreferred() {
  echo "fontsCheckPreferred --> listing Iosevka, JetBrains, GoMono and Meslo families"
  fontsRequireCommand fc-list || return 1
  fc-list : family | sort -u | grep -Ei 'Iosevka|JetBrains|GoMono|Meslo' || {
    printf 'No preferred font families found.\n' >&2
    return 1
  }
}

fontsMatch() {
  echo "fontsMatch --> displaying Fontconfig selected font and file"
  fontsRequireCommand fc-match || return 1
  local family="${1:-GoMono Nerd Font}"
  fc-match -f '%{family} | %{style} | %{file}\n' "$family"
}

fontsVerify() {
  echo "fontsVerify --> checking that each preferred font family is installed"
  fontsRequireCommand fc-list || return 1
  fontsRequireCommand fc-match || return 1
  local family matched available
  local failures=0
  for family in "${FONT_FAMILIES[@]}"; do
    # fc-match always falls back to another font; check for a real installed match.
    available="$(fc-list -f '%{family}\n' : | grep -Fi "$family" | head -n 1)"
    matched="$(fc-match -f '%{family}\n' "$family")"
    if [[ -n "$available" ]]; then
      printf '[FOUND] %-28s selected: %s\n' "$family" "$matched"
    else
      printf '[MISSING] %s (fallback: %s)\n' "$family" "$matched"
      ((failures+=1))
    fi
  done
  ((failures == 0)) || {
    printf '%d preferred font family/families missing.\n' "$failures" >&2
    return 1
  }
}

fontsHelp() {
  cat <<'HELP'
Font management functions (source font.sh first):
  fontsInstall           Install preferred Nerd Fonts using official pacman repos
  fontsRefreshCache      Refresh Fontconfig cache (modifies cache)
  fontsListInstalled     List all installed font families
  fontsCheckPreferred    List Iosevka, JetBrains, GoMono and Meslo families
  fontsMatch [family]    Show selected font and file (default: GoMono Nerd Font)
  fontsVerify            Verify all preferred font families are installed
  fontsHelp              Show this help

Examples:
  source Config1_developmentEnvironment/fonts/font.sh
  fontsInstall
  fontsRefreshCache
  fontsVerify
  fontsMatch 'GoMono Nerd Font'
HELP
}

# Like developmentEnvironment.sh, print the available functions when sourced.
# These are descriptions only; no packages are installed or settings changed.
echo ""
echo "=== Arch font functions loaded ==="
echo "fontsInstall --> installs preferred Nerd Fonts from configured pacman repos"
echo "fontsRefreshCache --> refreshes Fontconfig's font cache"
echo "fontsListInstalled --> lists all installed font families"
echo "fontsCheckPreferred --> lists Iosevka, JetBrains, GoMono and Meslo fonts"
echo "fontsMatch [family] --> displays the font and file Fontconfig selects"
echo "fontsVerify --> checks preferred fonts and reports missing families"
echo "fontsHelp --> shows usage examples"
echo "No changes made. Call a function to perform an action."
echo ""

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  fontsHelp
fi

