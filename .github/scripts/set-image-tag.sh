#!/usr/bin/env bash
# Usage: set-image-tag.sh <values file> <tag> <commit message>
set -euo pipefail

file=$1 tag=$2 message=$3

# Other deploys may push to main at the same time, so retry from its latest state.
for _ in 1 2 3 4 5; do
  git fetch --quiet origin main
  git reset --quiet --hard origin/main
  TAG="$tag" yq -i '.image.tag = strenv(TAG)' "$file"
  if git diff --quiet -- "$file"; then
    echo "$file already uses $tag"
    exit 0
  fi
  git commit --quiet -m "$message" -- "$file"
  if git push --quiet origin HEAD:main; then
    echo "$file now uses $tag"
    exit 0
  fi
  sleep 3
done
echo "Could not push to main. If the branch is protected, allow GitHub Actions to bypass it." >&2
exit 1
