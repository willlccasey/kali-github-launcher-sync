#!/bin/bash
# Mark old bundled repos as deprecated — point users to individual repos.

set -euo pipefail

GH_USER="${GH_USER:-willlccasey}"

deprecate() {
  local repo="$1"
  local body="$2"
  local work
  work="$(mktemp -d)"

  if ! gh repo view "${GH_USER}/${repo}" >/dev/null 2>&1; then
    echo "skip ${repo} (not found)"
    return
  fi

  gh repo clone "${GH_USER}/${repo}" "$work" -- --depth=1 2>/dev/null || {
    git clone "https://github.com/${GH_USER}/${repo}.git" "$work" --depth=1
  }
  cd "$work"

  cat >README.md <<EOF
# ${repo} (deprecated)

**This bundled repo is deprecated.** Install individual launchers instead:

${body}

Full catalog: [kali-custom-launchers](https://github.com/${GH_USER}/kali-custom-launchers)
EOF

  git add README.md
  if ! git diff --cached --quiet; then
    git commit -m "Deprecate bundled repo — use individual launcher repos"
    git push origin HEAD
    echo "deprecated ${repo}"
  else
    echo "unchanged ${repo}"
  fi
  rm -rf "$work"
}

deprecate kali-grok-launchers \
"- [kali-grok-build](https://github.com/${GH_USER}/kali-grok-build) — Grok Build interactive agent
- [kali-grok-composer](https://github.com/${GH_USER}/kali-grok-composer) — Grok Composer 2.5 Fast
- [kali-grok-yolo](https://github.com/${GH_USER}/kali-grok-yolo) — Grok YOLO / always-approve mode"

deprecate kali-tor-browser \
"- [kali-tor-browser](https://github.com/${GH_USER}/kali-tor-browser) — Tor Browser launcher
- [kali-tor-browser-new-identity](https://github.com/${GH_USER}/kali-tor-browser-new-identity) — New Tor identity"

deprecate kali-bettercap-ble \
"- [kali-bettercap-ble-launcher](https://github.com/${GH_USER}/kali-bettercap-ble-launcher) — Bettercap BLE device picker + commands
- [kali-bettercap-ble-pentest](https://github.com/${GH_USER}/kali-bettercap-ble-pentest) — Bettercap BLE web UI pentest"

echo "Done."