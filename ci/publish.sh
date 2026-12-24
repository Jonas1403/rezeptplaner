#!/usr/bin/env bash
# Legt die Ergebnisse auf den Branch ci-results/<branch>, damit sie per git abrufbar sind.
set -euo pipefail
SHA=$(git rev-parse HEAD)
REMOTE=$(git remote get-url origin)
AUTH=$(git config --get http.https://github.com/.extraheader || true)
echo "$SHA" > out/sha.txt
cd out
git init -q
git config user.name "ci"
git config user.email "ci@users.noreply.github.com"
[ -n "$AUTH" ] && git config http.https://github.com/.extraheader "$AUTH"
git add -A
git commit -qm "CI-Ergebnis $SHA"
git push -qf "$REMOTE" "HEAD:refs/heads/ci-results/$BRANCH"
