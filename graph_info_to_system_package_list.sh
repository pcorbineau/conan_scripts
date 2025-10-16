#!/usr/bin/env bash
# Requires jq: https://stedolan.github.io/jq/

# -----------------------------
# Script: Suggest system install commands from Conan graph JSON
# Reads JSON from stdin and suggests commands to install packages.
# Supports --array option to print packages as JSON-like lists without commands.
# -----------------------------

# Colors and emojis
GREEN="\033[1;32m"
YELLOW="\033[1;33m"
BLUE="\033[1;34m"
RESET="\033[0m"
ITALIC="\033[3m"


# Known package manager commands
declare -A PKG_CMD
PKG_CMD=(
  ["apt-get"]="apt install -y --no-install-recommends"
  ["yum"]="yum install -y"
  ["dnf"]="dnf install"
  ["apk"]="apk add --no-cache"
  ["brew"]="brew install"
  ["pacman"]="pacman -S --noconfirm"
  ["choco"]="choco install --yes"
  ["zypper"]="zypper --non-interactive in"
  ["pkg"]="pkg install -y"
  ["pkgutil"]="pkgutil --install --yes"
)

# Read JSON from stdin
GRAPH_JSON=$(cat)
echo ""
echo -e "${BLUE}📦 Conan System Package Installer Suggestion${RESET}"

# Help message
show_help() {
  echo
  echo "Usage: $0 [OPTIONS]"
  echo
  echo "Reads Conan graph JSON from stdin and prints package install suggestions."
  echo
  echo "Options:"
  echo "  --array       Print packages as JSON-like lists instead of install commands."
  echo "  --help        Show this help message and exit."
  echo
  echo "Example:"
  echo "  conan info . --json - | $0 --array"
  exit 0
}

# Check arguments
if [[ "$1" == "--help" ]]; then
  show_help
fi

if [[ -n "$1" ]] && [[ "$1" != "--array" ]]; then
  echo -e "${YELLOW}⚠️  Unknown option: $1${RESET}"
  show_help
fi

# Check for --array option
ARRAY_MODE=0
if [[ "$1" == "--array" ]]; then
  ARRAY_MODE=1
fi

# Short description
echo -e "${ITALIC}This script reads system_requires from Conan graph JSON and suggests commands to install packages.${RESET}"
if [[ $ARRAY_MODE -eq 1 ]]; then
  echo -e "${ITALIC}Running in ${YELLOW}--array${RESET}${ITALIC} mode: packages will be printed as JSON-like lists.${RESET}"
fi
echo


# Extract all system_requires keys and packages
mapfile -t PKG_LIST < <(
  echo "$GRAPH_JSON" | jq -r '
    .graph.nodes[]?.system_requires? // {}
    | to_entries[]
    | "\(.key)\t\(.value.install[]?)"
  '
)

# Group packages by package manager
declare -A PACKAGES_BY_PM

for entry in "${PKG_LIST[@]}"; do
  pkg_mgr="${entry%%$'\t'*}"
  pkg="${entry#*$'\t'}"
  PACKAGES_BY_PM["$pkg_mgr"]+="$pkg "
done

# Iterate over package managers
for pkg_mgr in "${!PACKAGES_BY_PM[@]}"; do
  if [[ $ARRAY_MODE -eq 1 ]]; then
	  # Deduplicate packages and join as JSON-like list with spaces
	  packages=$(echo "${PACKAGES_BY_PM[$pkg_mgr]}" \
           | tr ' ' '\n' \
           | sort -u \
           | grep -v '^$' \
           | paste -sd "," -)

	  echo -e "${GREEN}${pkg_mgr}:${RESET} [${packages}]"
  else
    if [[ -n "${PKG_CMD[$pkg_mgr]}" ]]; then
      echo -e "📥 ${GREEN}Using ${pkg_mgr}:${RESET}"
    else
      echo -e "⚠️ ${YELLOW}Unknown package manager: ${pkg_mgr}${RESET}"
    fi
    echo -e "  ${PKG_CMD[$pkg_mgr]}$(echo "${PACKAGES_BY_PM[$pkg_mgr]}" | tr ' ' '\n' | sort -u | tr '\n' ' ' | sed 's/ $//')"
    echo ""
  fi
done

