#!/bin/bash
# Runs on GitHub. Joins the parts of a build, checks them, and releases it.
set -euo pipefail
n=$(tr -d '\r\n' < version.txt)
[[ "$n" =~ ^[0-9]+$ ]] || { echo "Bad build number"; exit 1; }
[[ "$BRANCH" == "send-$n" ]] || { echo "Branch and build number differ"; exit 1; }

mkdir out
for first in parts/*.000; do
  name=$(basename "$first" .000)
  cat "parts/$name".[0-9][0-9][0-9] > "out/$name"
  rm "parts/$name".[0-9][0-9][0-9]
done
(cd out && sha256sum -c ../sums.txt)

# A draft can't be seen, so nobody ever gets half an update.
if [[ "$(gh release view "build-$n" --json isDraft --jq .isDraft 2>/dev/null || true)" == "true" ]]; then
  gh release delete "build-$n" --yes      # left by a try that failed; a finished release is never touched
fi
gh release create "build-$n" out/* --draft --title "Build $n" --notes-file notes.txt --target main
gh release edit "build-$n" --draft=false --latest

# The parts are in the release now.
gh api -X DELETE "repos/$GH_REPO/git/refs/heads/$BRANCH" || true
gh api -X DELETE "repos/$GH_REPO/git/refs/heads/parts-$n" || true
