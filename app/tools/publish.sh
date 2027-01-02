#!/usr/bin/env bash
# bash app/tools/publish.sh [--push REMOTE] : one parentless gh-pages commit from app/dist
set -euo pipefail
if (( $# )) && [[ $# != 2 || $1 != --push || $2 == -* ]]; then echo "Usage: bash app/tools/publish.sh [--push REMOTE]" >&2; exit 2; fi
cd "$(dirname "$0")/../.."
[[ -f app/dist/index.html ]] || { echo "Run npm run build in app first." >&2; exit 1; }
touch app/dist/.nojekyll
export GIT_INDEX_FILE="$(git rev-parse --absolute-git-dir)/pages-index"
trap 'rm -f "$GIT_INDEX_FILE"' EXIT
rm -f "$GIT_INDEX_FILE"
git --work-tree=app/dist -c core.autocrlf=false add -f -A
commit=$(git commit-tree "$(git write-tree)" -m "Publish Sarfaranga Rally")
git update-ref refs/heads/gh-pages "$commit"
echo "Prepared gh-pages $commit"
if (( $# )); then git push --force-with-lease --no-follow-tags "$2" gh-pages:gh-pages; fi
