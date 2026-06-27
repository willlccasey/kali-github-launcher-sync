#!/bin/bash
# Interactive menu: publish Kali desktop launchers as standalone GitHub repos.
# Each app gets its own repo; kali-custom-launchers is the index/catalog only.

set -euo pipefail

CONFIG="$HOME/.config/gh-launcher-sync/config"
SPLIT="$HOME/bin/gh-launcher-sync/split-packages.sh"
PUBLISH="$HOME/bin/gh-launcher-sync/publish-packages.sh"
PACKAGES_CONF="$HOME/bin/gh-launcher-sync/packages.conf"
# shellcheck source=/dev/null
source "$CONFIG"

INDEX_REPO="${INDEX_REPO:-kali-custom-launchers}"
REPO_FULL="${GH_USER}/${INDEX_REPO}"
PACKAGES_DIR="${PACKAGES_OUT:-$HOME/.local/share/gh-launcher-sync/packages}"
WORK_DIR="$HOME/.local/share/gh-launcher-sync/repo"

RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
NC='\033[0m'

pause() {
  read -r -p "Press Enter to continue..."
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

ensure_gh() {
  if ! have_cmd gh; then
    echo -e "${RED}gh CLI is not installed.${NC}"
    echo "Install with: sudo apt install gh"
    exit 1
  fi
}

ensure_git_identity() {
  local login
  login="$(gh api user -q .login 2>/dev/null || echo "$GH_USER")"
  if [[ -z "$(git config --global user.name 2>/dev/null || true)" ]]; then
    git config --global user.name "$login"
    echo -e "${GREEN}Set git user.name -> $login${NC}"
  fi
  if [[ -z "$(git config --global user.email 2>/dev/null || true)" ]]; then
    git config --global user.email "${login}@users.noreply.github.com"
    echo -e "${GREEN}Set git user.email -> ${login}@users.noreply.github.com${NC}"
  fi
}

gh_status() {
  echo -e "${CYAN}=== GitHub CLI Status ===${NC}"
  if gh auth status 2>&1; then
    echo
    gh api user --jq '"Logged in as: \(.login)\nProfile: \(.html_url)"' 2>/dev/null || true
    echo
    echo -e "Index repo: ${YELLOW}${REPO_FULL}${NC} (${REPO_VISIBILITY})"
    echo -e "Packages:   ${YELLOW}$(grep -cE '^[^#].*\|' "$PACKAGES_CONF" 2>/dev/null || echo 0)${NC} standalone launcher repos"
    if gh repo view "$REPO_FULL" --json name,url,pushedAt 2>/dev/null | jq -r '"Index exists: \(.name)\nURL: \(.url)\nLast push: \(.pushedAt)"' 2>/dev/null; then
      :
    else
      echo -e "${YELLOW}Index repo not created yet.${NC}"
    fi
  else
    echo -e "${RED}Not logged in. Use menu option 2 to authenticate.${NC}"
  fi
  echo
  pause
}

gh_login() {
  echo -e "${CYAN}=== GitHub Login ===${NC}"
  echo "A browser window will open for GitHub authentication."
  echo "Recommended: gh auth login -h github.com -p https -w"
  echo
  read -r -p "Press Enter to start login (Ctrl+C to cancel)..."
  gh auth login -h github.com -p https -w
  ensure_git_identity
  GH_USER="$(gh api user -q .login)"
  sed -i "s/^GH_USER=.*/GH_USER=${GH_USER}/" "$CONFIG"
  echo -e "${GREEN}Authenticated as ${GH_USER}${NC}"
  pause
}

configure_index() {
  echo -e "${CYAN}=== Configure Index Repository ===${NC}"
  local new_name new_vis
  read -r -p "Index repo name [${INDEX_REPO}]: " new_name
  new_name="${new_name:-$INDEX_REPO}"
  echo "Visibility: public | private"
  read -r -p "Visibility [${REPO_VISIBILITY}]: " new_vis
  new_vis="${new_vis:-$REPO_VISIBILITY}"

  INDEX_REPO="$new_name"
  REPO_VISIBILITY="$new_vis"
  REPO_FULL="${GH_USER}/${INDEX_REPO}"

  if grep -q '^INDEX_REPO=' "$CONFIG" 2>/dev/null; then
    sed -i "s/^INDEX_REPO=.*/INDEX_REPO=${INDEX_REPO}/" "$CONFIG"
  else
    echo "INDEX_REPO=${INDEX_REPO}" >>"$CONFIG"
  fi
  sed -i "s/^REPO_NAME=.*/REPO_NAME=${INDEX_REPO}/" "$CONFIG"
  sed -i "s/^REPO_VISIBILITY=.*/REPO_VISIBILITY=${REPO_VISIBILITY}/" "$CONFIG"

  echo -e "${GREEN}Index set to ${REPO_FULL} (${REPO_VISIBILITY})${NC}"
  pause
}

preview_packages() {
  echo -e "${CYAN}=== Preview Standalone Packages ===${NC}"
  echo "Packages defined in: $PACKAGES_CONF"
  echo
  while IFS='|' read -r pkg_id repo desc _; do
    [[ "$pkg_id" =~ ^#.*$ || -z "$pkg_id" ]] && continue
    printf "  %-28s  %s\n" "$repo" "$desc"
  done <"$PACKAGES_CONF"
  echo
  if [[ -d "$PACKAGES_DIR" ]]; then
    echo -e "${GREEN}Built packages in:${NC} $PACKAGES_DIR"
    find "$PACKAGES_DIR" -mindepth 1 -maxdepth 1 -type d -printf '  %f\n' | sort
  else
    echo -e "${YELLOW}No built packages yet — use option 4 to build.${NC}"
  fi
  echo
  pause
}

build_packages() {
  echo -e "${CYAN}=== Build Standalone Packages (local only) ===${NC}"
  echo "Reads packages.conf and builds one installable folder per launcher."
  echo "Output: $PACKAGES_DIR"
  echo
  "$SPLIT"
  echo
  pause
}

publish_packages() {
  echo -e "${CYAN}=== Publish Standalone Repos to GitHub ===${NC}"
  if ! gh auth status >/dev/null 2>&1; then
    echo -e "${RED}Not authenticated. Use option 2 first.${NC}"
    pause
    return
  fi

  ensure_git_identity
  GH_USER="$(gh api user -q .login 2>/dev/null || echo "$GH_USER")"

  echo "This will push each built package to its own GitHub repo, e.g.:"
  echo "  willlccasey/kali-wifite"
  echo "  willlccasey/kali-jam-fi"
  echo "  ..."
  echo
  read -r -p "Type YES to continue: " confirm
  [[ "$confirm" == "YES" ]] || { echo "Cancelled."; pause; return; }

  if [[ ! -d "$PACKAGES_DIR" ]] || [[ -z "$(find "$PACKAGES_DIR" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -1)" ]]; then
    echo "Building packages first..."
    "$SPLIT"
  fi

  "$PUBLISH"
  echo -e "${GREEN}Published standalone repos. Catalog: https://github.com/${GH_USER}/${INDEX_REPO}${NC}"
  pause
}

clone_index() {
  echo -e "${CYAN}=== Clone Index / Catalog ===${NC}"
  REPO_FULL="${GH_USER}/${INDEX_REPO}"
  if ! gh repo view "$REPO_FULL" >/dev/null 2>&1; then
    echo -e "${RED}Repository ${REPO_FULL} does not exist yet.${NC}"
    pause
    return
  fi

  rm -rf "$WORK_DIR"
  gh repo clone "$REPO_FULL" "$WORK_DIR"
  echo -e "${GREEN}Cloned index to ${WORK_DIR}${NC}"
  echo "See APPS.md for per-app clone URLs. Install one app with:"
  echo "  gh repo clone willlccasey/kali-wifite && cd kali-wifite && ./install.sh"
  pause
}

main_menu() {
  while true; do
    clear
    echo -e "${CYAN}╔══════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║     GitHub Launcher Sync (gh CLI)        ║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════╝${NC}"
    echo
    echo "  Account: ${GH_USER}    Index: ${INDEX_REPO} (${REPO_VISIBILITY})"
    echo
    echo "  1) Check gh / GitHub status"
    echo "  2) Login / re-authenticate gh"
    echo "  3) Configure index repository"
    echo "  4) Preview packages (list only, no upload)"
    echo "  5) Build packages locally (split-packages.sh)"
    echo "  6) Publish to GitHub (one repo per launcher)"
    echo "  7) Clone index / catalog (APPS.md)"
    echo "  0) Exit"
    echo
    read -r -p "Choice: " choice
    case "$choice" in
      1) gh_status ;;
      2) gh_login ;;
      3) configure_index ;;
      4) preview_packages ;;
      5) build_packages ;;
      6) publish_packages ;;
      7) clone_index ;;
      0|q|Q) exit 0 ;;
      *) echo "Invalid choice"; sleep 1 ;;
    esac
  done
}

ensure_gh
ensure_git_identity
main_menu