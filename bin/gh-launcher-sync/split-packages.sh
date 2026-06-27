#!/bin/bash
# Build standalone installable packages (one per launcher) from packages.conf

set -euo pipefail

CONF="$HOME/bin/gh-launcher-sync/packages.conf"
SRC_REPO="${SRC_REPO:-$HOME/.local/share/gh-launcher-sync/repo}"
OUT="${PACKAGES_OUT:-$HOME/.local/share/gh-launcher-sync/packages}"
ICONS_SRC="$SRC_REPO/icons"
PICTURES="$HOME/Pictures"

mkdir -p "$OUT"

copy_path() {
  local rel="$1"
  local dest_root="$2"
  local src dest

  case "$rel" in
    bin/*)
      src="$HOME/${rel}"
      dest="$dest_root/${rel}"
      mkdir -p "$(dirname "$dest")"
      if [[ -f "$src" ]]; then
        cp -a "$src" "$dest"
      elif [[ -d "$src" ]]; then
        rsync -a --exclude='.git' --exclude='__pycache__' --exclude='venv' "$src/" "$dest/"
      else
        echo "  warn: missing $src" >&2
      fi
      ;;
    .local/bin/*)
      src="$HOME/${rel}"
      dest="$dest_root/${rel}"
      mkdir -p "$(dirname "$dest")"
      cp -a "$src" "$dest" 2>/dev/null || echo "  warn: missing $src" >&2
      ;;
    home/*)
      src="$HOME/${rel#home/}"
      dest="$dest_root/${rel#home/}"
      mkdir -p "$(dirname "$dest")"
      if [[ -d "$src" ]]; then
        rsync -a --exclude='.git' --exclude='__pycache__' --exclude='venv' --exclude='.pytest_cache' "$src/" "$dest/"
      elif [[ -f "$src" ]]; then
        cp -a "$src" "$dest"
      else
        echo "  warn: missing $src" >&2
      fi
      ;;
    *)
      echo "  warn: unknown path prefix $rel" >&2
      ;;
  esac
}

icon_for_desktop() {
  local desktop="$1"
  local icon_line path base
  icon_line="$(grep -E '^Icon=' "$desktop" 2>/dev/null | head -1 || true)"
  [[ -n "$icon_line" ]] || return 0
  path="${icon_line#Icon=}"
  path="${path//%[uU]/\$USER}"
  path="${path//\$HOME/$HOME}"
  if [[ -f "$path" ]]; then
    base="$(basename "$path")"
    cp -a "$path" "$2/icons/$base"
    echo "icons/$base"
  fi
}

write_install_sh() {
  local pkg_dir="$1"
  cat >"$pkg_dir/install.sh" <<'INSTALL'
#!/usr/bin/env bash
# Install this launcher package into the current user's home directory.
set -euo pipefail
PKG="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

install -d "$HOME/bin" "$HOME/Desktop" "$HOME/.local/bin" "$HOME/.local/share/applications"

if [[ -d "$PKG/bin" ]]; then
  rsync -a "$PKG/bin/" "$HOME/bin/"
fi
if [[ -d "$PKG/.local/bin" ]]; then
  rsync -a "$PKG/.local/bin/" "$HOME/.local/bin/"
fi
if [[ -d "$PKG/icons" ]]; then
  install -d "$HOME/Pictures" "$HOME/.local/share/icons"
  rsync -a "$PKG/icons/" "$HOME/Pictures/"
  rsync -a "$PKG/icons/" "$HOME/.local/share/icons/"
fi

# Copy top-level scripts/dirs (network-reset.sh, intercept/, etc.)
for item in "$PKG"/*; do
  base="$(basename "$item")"
  case "$base" in
    bin|.local|desktop|icons|README.md|install.sh|.git|.gitignore) continue ;;
  esac
  if [[ -d "$item" ]]; then
    rsync -a --exclude='venv' --exclude='__pycache__' "$item/" "$HOME/$base/"
  elif [[ -f "$item" ]]; then
    cp -a "$item" "$HOME/$base"
    chmod +x "$HOME/$base" 2>/dev/null || true
  fi
done

for desktop in "$PKG"/desktop/*.desktop; do
  [[ -f "$desktop" ]] || continue
  name="$(basename "$desktop")"
  sed -e "s|/home/will|$HOME|g" "$desktop" >"$HOME/Desktop/$name"
  cp -a "$HOME/Desktop/$name" "$HOME/.local/share/applications/$name"
  chmod +x "$HOME/Desktop/$name" 2>/dev/null || true
done

echo "Installed to \$HOME/Desktop and \$HOME/bin (see README.md)"
INSTALL
  chmod +x "$pkg_dir/install.sh"
}

while IFS='|' read -r pkg_id repo desc desktops paths; do
  [[ "$pkg_id" =~ ^#.*$ || -z "$pkg_id" ]] && continue
  pkg_dir="$OUT/$repo"
  rm -rf "$pkg_dir"
  mkdir -p "$pkg_dir/desktop" "$pkg_dir/icons"

  echo "Building $repo ..."

  find_desktop() {
    local d="$1"
    for candidate in \
      "$SRC_REPO/desktop/$d" \
      "$HOME/Desktop/$d" \
      "$HOME/.local/share/applications/$d"; do
      if [[ -f "$candidate" ]]; then
        echo "$candidate"
        return 0
      fi
    done
    return 1
  }

  IFS=',' read -ra DESK_ARR <<<"$desktops"
  for d in "${DESK_ARR[@]}"; do
    [[ -z "$d" ]] && continue
    if src_desktop="$(find_desktop "$d")"; then
      cp -a "$src_desktop" "$pkg_dir/desktop/"
      icon_for_desktop "$src_desktop" "$pkg_dir" >/dev/null || true
    else
      echo "  warn: desktop $d not found" >&2
    fi
  done

  if [[ -n "$paths" ]]; then
    IFS=',' read -ra PATH_ARR <<<"$paths"
    for p in "${PATH_ARR[@]}"; do
      [[ -z "$p" ]] && continue
      copy_path "$p" "$pkg_dir"
    done
  fi

  write_install_sh "$pkg_dir"

  cat >"$pkg_dir/README.md" <<EOF
# ${repo}

${desc}

Standalone Kali Linux desktop launcher — install only this app without the full launcher bundle.

## Install

\`\`\`bash
git clone https://github.com/willlccasey/${repo}.git
cd ${repo}
./install.sh
\`\`\`

Or with GitHub CLI:

\`\`\`bash
gh repo clone willlccasey/${repo}
cd ${repo} && ./install.sh
\`\`\`

## What gets installed

- Desktop icon → \`~/Desktop/\`
- App menu entry → \`~/.local/share/applications/\`
- Scripts → \`~/bin/\` and/or \`~/.local/bin/\`

## Requirements

See the launcher comments and scripts for Kali packages, hardware, and sudo setup specific to this tool.

## All launchers

Browse the full catalog: [kali-custom-launchers](https://github.com/willlccasey/kali-custom-launchers) (index of every standalone repo).

For authorized use on systems you own or have permission to test.
EOF

  if [[ "$pkg_id" == "intercept" ]]; then
    cat >>"$pkg_dir/README.md" <<'EOF'

## INTERCEPT setup

After install, run `~/intercept/setup.sh` once if needed. Python venv is not bundled — recreate with:

```bash
cd ~/intercept && python3 -m venv venv && ./venv/bin/pip install -r requirements.txt
```
EOF
  fi

  if [[ "$pkg_id" == "sdrtrunk" ]]; then
    cat >>"$pkg_dir/README.md" <<'EOF'

## Note

This package is the desktop launcher only. Install [SDRTrunk](https://github.com/DSheirer/sdrtrunk) separately and edit the `.desktop` `Exec=` path if needed.
EOF
  fi

  if [[ "$pkg_id" == "portapack-sd-flash" ]]; then
    cat >>"$pkg_dir/README.md" <<'EOF'

## Note

Includes `flash-sd.sh` only. You need PortaPack Mayhem `sdcard_staging` files on disk — edit paths in `~/portapack-mayhem/flash-sd.sh` after install.
EOF
  fi

  if [[ "$pkg_id" == "data-drive-1000gb" ]]; then
    cat >>"$pkg_dir/README.md" <<'EOF'

## Note

This launcher opens a machine-specific volume path. After install, edit the `.desktop` `Exec=` line to match your data partition mount point or UUID.
EOF
  fi

  if [[ "$pkg_id" =~ ^(kismet-nrf-ble|wireshark-nrf-ble|sdrpp|ocr-select-gtk|ocr-select-qt)$ ]]; then
    cat >>"$pkg_dir/README.md" <<'EOF'

## Note

Desktop launcher only — install the underlying app from Kali packages (`kismet`, `wireshark`, `sdrpp`, `gimagereader-gtk`, `gimagereader-qt6`) if needed.
EOF
  fi

  echo "  -> $pkg_dir"
done <"$CONF"

# Remove packages no longer defined in packages.conf
active_repos=()
while IFS='|' read -r _ repo _ _; do
  [[ "$repo" =~ ^#.*$ || -z "$repo" ]] && continue
  active_repos+=("$repo")
done <"$CONF"
for existing in "$OUT"/*; do
  [[ -d "$existing" ]] || continue
  base="$(basename "$existing")"
  keep=false
  for r in "${active_repos[@]}"; do
    [[ "$base" == "$r" ]] && keep=true && break
  done
  $keep || rm -rf "$existing"
done

echo "Built $(find "$OUT" -mindepth 1 -maxdepth 1 -type d | wc -l) packages in $OUT"