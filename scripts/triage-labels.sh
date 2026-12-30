#!/usr/bin/env bash
# Read-only by default. Keep existing definitions and issue state intact.
set -euo pipefail
case "$*" in
  ""|--apply) ;;
  *) echo "Usage: scripts/triage-labels.sh [--apply]" >&2; exit 1 ;;
esac
repo=michft/onon
existing=$(gh label list --repo "$repo" --limit 1000 --json name --jq '.[].name')
while IFS='|' read -r name color description; do
  if ! grep -Fxiq -- "$name" <<<"$existing"; then
    echo "Missing $name"
    if [[ ${1:-} == --apply ]]; then
      gh label create "$name" --repo "$repo" --color "$color" --description "$description"
    fi
  fi
done <<'LABELS'
bug|d73a4a|Something is broken
enhancement|a2eeef|New feature or improvement
needs-triage|fbca04|Awaiting maintainer evaluation
needs-info|d4c5f9|Waiting for specific evidence from the reporter
ready-for-agent|0e8a16|Accepted and specified for an assigned agent
ready-for-human|1d76db|Accepted and needs human judgment or implementation
wontfix|ffffff|Declined with a reason
via-triage|ededed|Came through the triage workflow
LABELS
