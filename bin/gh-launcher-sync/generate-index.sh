#!/bin/bash
# Generate APPS.md and README.md for the kali-custom-launchers index from packages.conf

set -euo pipefail

CONF="$HOME/bin/gh-launcher-sync/packages.conf"
OUT="${INDEX_DIR:-$HOME/.local/share/gh-launcher-sync/repo}"
GH_USER="${GH_USER:-willlccasey}"

mkdir -p "$OUT"

category_for() {
  case "$1" in
    wifite|jam-fi|wifi-pentest-kit|wifi-cards|network-reset|chasing-your-tail-ng|ip-mac-changer)
      echo "wifi" ;;
    hackrf-tools|imsi-catcher|sdrtrunk|sdrpp|urh|portapack-sd-flash)
      echo "sdr" ;;
    bluetooth-tools|spam-jam|bettercap-ble-launcher|bettercap-ble-pentest|nrf-connect|nrf-ble-pentest|kismet-nrf-ble|wireshark-nrf-ble|sniffer-usb-manager|ubertooth-util|ubertooth-tui)
      echo "bluetooth" ;;
    tor-browser|tor-browser-new-identity)
      echo "privacy" ;;
    grok-build|grok-composer|grok-yolo)
      echo "grok" ;;
    *)
      echo "utilities" ;;
  esac
}

title_for() {
  local repo="$1"
  echo "${repo#kali-}" | tr '-' ' ' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) substr($i,2)}1'
}

declare -A CAT_WIFI CAT_SDR CAT_BT CAT_PRIV CAT_GROK CAT_UTIL

while IFS='|' read -r pkg_id repo desc _; do
  [[ "$pkg_id" =~ ^#.*$ || -z "$pkg_id" ]] && continue
  title="$(title_for "$repo")"
  line="| ${title} | [${repo}](https://github.com/${GH_USER}/${repo}) | \`gh repo clone ${GH_USER}/${repo} && cd ${repo} && ./install.sh\` | ${desc} |"
  case "$(category_for "$pkg_id")" in
    wifi) CAT_WIFI["$repo"]="$line" ;;
    sdr) CAT_SDR["$repo"]="$line" ;;
    bluetooth) CAT_BT["$repo"]="$line" ;;
    privacy) CAT_PRIV["$repo"]="$line" ;;
    grok) CAT_GROK["$repo"]="$line" ;;
    utilities) CAT_UTIL["$repo"]="$line" ;;
  esac
done <"$CONF"

count="$(grep -cE '^[^#].*\|' "$CONF")"

cat >"$OUT/APPS.md" <<EOF
# App Catalog — Standalone Repos

Each launcher is its **own** GitHub repo (${count} apps). Clone one, run \`./install.sh\`, done. Nothing is bundled.

---

## Wi-Fi / wireless

| App | Repo | Install | What it does |
|---|---|---|---|
$(printf '%s\n' "${CAT_WIFI[@]}" | sort)
## SDR / radio / GSM

| App | Repo | Install | What it does |
|---|---|---|---|
$(printf '%s\n' "${CAT_SDR[@]}" | sort)
## Bluetooth / BLE

| App | Repo | Install | What it does |
|---|---|---|---|
$(printf '%s\n' "${CAT_BT[@]}" | sort)
## Privacy / Tor

| App | Repo | Install | What it does |
|---|---|---|---|
$(printf '%s\n' "${CAT_PRIV[@]}" | sort)
## Grok / AI

| App | Repo | Install | What it does |
|---|---|---|---|
$(printf '%s\n' "${CAT_GROK[@]}" | sort)
## Utilities

| App | Repo | Install | What it does |
|---|---|---|---|
$(printf '%s\n' "${CAT_UTIL[@]}" | sort)
## Linux Mint (separate)

| App | Repo | What it does |
|---|---|---|
| YouTube Ripper | [youtube-ripper](https://github.com/${GH_USER}/youtube-ripper) | YouTube downloader (Mint) |
| Web Ripper | [web-ripper](https://github.com/${GH_USER}/web-ripper) | Web page archiver (Mint) |
| USB Drive Repair | [usb-drive-repair](https://github.com/${GH_USER}/usb-drive-repair) | USB drive repair (Mint) |
EOF

cat >"$OUT/README.md" <<EOF
# Kali Custom Launchers (Index)

Catalog and install links for **${count} standalone** Kali Linux desktop launcher repos.  
Each app lives in its own repository — install only what you need.

## Quick install (one app)

\`\`\`bash
gh repo clone ${GH_USER}/kali-wifite   # example
cd kali-wifite && ./install.sh
\`\`\`

See **[APPS.md](APPS.md)** for the full list with descriptions and clone URLs.

## Publish / update from your machine

\`\`\`bash
~/bin/gh-launcher-sync/split-packages.sh
~/bin/gh-launcher-sync/publish-packages.sh
\`\`\`

For authorized use on systems you own or have permission to test.
EOF

echo "Generated index (${count} apps) -> $OUT"