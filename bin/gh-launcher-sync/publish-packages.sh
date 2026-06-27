#!/bin/bash
# Create GitHub repos and push each standalone launcher package.

set -euo pipefail

CONF="$HOME/bin/gh-launcher-sync/packages.conf"
PACKAGES="${PACKAGES_OUT:-$HOME/.local/share/gh-launcher-sync/packages}"

gh auth status >/dev/null 2>&1 || { echo "gh not authenticated"; exit 1; }
gh auth setup-git

while IFS='|' read -r pkg_id repo desc _; do
  [[ "$pkg_id" =~ ^#.*$ || -z "$pkg_id" ]] && continue
  pkg_dir="$PACKAGES/$repo"
  [[ -d "$pkg_dir" ]] || { echo "skip $repo (not built)"; continue; }

  echo "Publishing $repo ..."
  if ! gh repo view "willlccasey/$repo" >/dev/null 2>&1; then
    gh repo create "willlccasey/$repo" --public --description "$desc"
  else
    gh repo edit "willlccasey/$repo" --description "$desc"
  fi

  work="$pkg_dir-publish"
  rm -rf "$work"
  cp -a "$pkg_dir" "$work"
  cd "$work"
  [[ -f .gitignore ]] || cat >.gitignore <<'EOF'
venv/
__pycache__/
*.pyc
.env
EOF
  if [[ ! -d .git ]]; then
    git init -b main
    git add -A
    git commit -m "Initial standalone launcher package: $repo"
    git remote add origin "https://github.com/willlccasey/${repo}.git"
    git push -u origin main
  else
    git add -A
    if ! git diff --cached --quiet; then
      git commit -m "Update standalone launcher package"
      git push origin main
    fi
  fi
  echo "  pushed https://github.com/willlccasey/$repo"
done <"$CONF"

echo "Done."