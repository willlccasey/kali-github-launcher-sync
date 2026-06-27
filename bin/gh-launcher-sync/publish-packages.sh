#!/bin/bash
# Create GitHub repos and push each standalone launcher package.

set -euo pipefail

CONF="$HOME/bin/gh-launcher-sync/packages.conf"
PACKAGES="${PACKAGES_OUT:-$HOME/.local/share/gh-launcher-sync/packages}"
GENERATE="$HOME/bin/gh-launcher-sync/generate-index.sh"
DEPRECATE="$HOME/bin/gh-launcher-sync/deprecate-bundled.sh"
INDEX_REPO="${INDEX_REPO:-kali-custom-launchers}"
INDEX_DIR="${INDEX_DIR:-$HOME/.local/share/gh-launcher-sync/repo}"
GH_USER="$(gh api user -q .login 2>/dev/null || echo willlccasey)"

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

echo "Updating index ${INDEX_REPO} ..."
GH_USER="$GH_USER" "$GENERATE"

index_work="$INDEX_DIR-publish"
rm -rf "$index_work"
cp -a "$INDEX_DIR" "$index_work"
cd "$index_work"
if [[ ! -d .git ]]; then
  gh repo clone "${GH_USER}/${INDEX_REPO}" "$index_work-tmp" -- --depth=1 2>/dev/null || true
  if [[ -d "$index_work-tmp/.git" ]]; then
    cp -a "$index_work-tmp/.git" "$index_work/"
    rm -rf "$index_work-tmp"
    cd "$index_work"
    cp -a "$INDEX_DIR/README.md" "$INDEX_DIR/APPS.md" .
  else
    git init -b main
    git remote add origin "https://github.com/${GH_USER}/${INDEX_REPO}.git"
  fi
fi
git add README.md APPS.md
if ! git diff --cached --quiet; then
  git commit -m "Update catalog — $(grep -cE '^[^#].*\|' "$CONF") standalone launcher repos"
  git push -u origin main 2>/dev/null || git push origin main
  echo "  pushed https://github.com/${GH_USER}/${INDEX_REPO}"
fi

echo "Deprecating old bundled repos ..."
"$DEPRECATE"

echo "Done."