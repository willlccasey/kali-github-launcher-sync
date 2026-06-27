# kali-github-launcher-sync

GitHub Launcher Sync — publish Kali launchers to individual GitHub repos

Standalone Kali Linux desktop launcher — install only this app without the full launcher bundle.

## Install

```bash
git clone https://github.com/willlccasey/kali-github-launcher-sync.git
cd kali-github-launcher-sync
./install.sh
```

Or with GitHub CLI:

```bash
gh repo clone willlccasey/kali-github-launcher-sync
cd kali-github-launcher-sync && ./install.sh
```

## What gets installed

- Desktop icon → `~/Desktop/`
- App menu entry → `~/.local/share/applications/`
- Scripts → `~/bin/` and/or `~/.local/bin/`

## Requirements

See the launcher comments and scripts for Kali packages, hardware, and sudo setup specific to this tool.

## All launchers

Browse the full catalog: [kali-custom-launchers](https://github.com/willlccasey/kali-custom-launchers) (index of every standalone repo).

For authorized use on systems you own or have permission to test.
