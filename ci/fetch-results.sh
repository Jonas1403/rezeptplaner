#!/usr/bin/env bash
# Wartet auf das CI-Ergebnis des aktuellen Commits und entpackt es nach .ci-results/
set -uo pipefail
BRANCH=$(git rev-parse --abbrev-ref HEAD)
SHA=$(git rev-parse HEAD)
for _ in $(seq 1 18); do
  if git fetch -q origin "ci-results/$BRANCH" 2>/dev/null \
     && [ "$(git show FETCH_HEAD:sha.txt)" = "$SHA" ]; then
    rm -rf .ci-results && mkdir .ci-results
    git archive FETCH_HEAD | tar -x -C .ci-results
    echo "Status: $(cat .ci-results/status.txt)"
    cat .ci-results/errors.txt 2>/dev/null | head -40
    ls .ci-results
    exit 0
  fi
  sleep 30
done
echo "Noch kein Ergebnis für $SHA. Erneut ausführen."
exit 1
