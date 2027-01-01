#!/usr/bin/env bash
# bash tools/web/publish.sh [--push origin]
set -euo pipefail
if (( $# )) && [[ $# != 2 || $1 != --push || -z ${2:-} || ${2:-} == -* ]]; then
  echo "Usage: bash tools/web/publish.sh [--push REMOTE]" >&2
  exit 2
fi
cd "$(dirname "$0")/../.."
ref=refs/heads/gh-pages
if git worktree list --porcelain | grep -Fx "branch $ref" >/dev/null; then
  echo "gh-pages is checked out. Switch that worktree to another branch first." >&2
  exit 1
fi
old=$(git rev-parse --verify --quiet "$ref" || true)
tmp=$(mktemp -d build/pages.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
site=$tmp/site
mkdir "$site"
if [[ -f build/web/index.pck ]]; then
  cp build/web/index.{html,pck} build/web/deosai.{json,pck} "$site/"
  node tools/web/split.mjs "$site"
fi
if [[ -z ${PYTHON:-} ]]; then
  PYTHON=$HOME/tools/skardu-py/Scripts/python.exe
  [[ -x $PYTHON ]] || PYTHON=$(command -v python3 || command -v python) || { echo "Set PYTHON to Python 3." >&2; exit 1; }
fi
"$PYTHON" tools/web/credits.py "$site"
node tools/web/stage.mjs "$site"
touch "$site/.nojekyll"

export GIT_INDEX_FILE="$(git rev-parse --show-toplevel)/$tmp/index"
git --work-tree="$site" -c core.autocrlf=false add -f -A
tree=$(git write-tree)
commit=$(git commit-tree "$tree" -m "Publish Sarfaranga Rally")
git update-ref "$ref" "$commit" "$old"
echo "Prepared gh-pages $commit"
# Force-update on purpose. A parentless snapshot keeps old builds out of the branch history.
if (( $# )); then
  git push --force-with-lease --no-follow-tags "$2" "$ref:$ref"
fi
