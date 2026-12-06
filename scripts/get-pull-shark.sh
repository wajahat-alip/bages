#!/usr/bin/env bash
# Creates N branches, opens pull requests, and merges them automatically for Pull Shark.
# Usage:
#   ./scripts/get-pull-shark.sh <owner> <repo> <token> [count]
#   GH_TOKEN=... PR_COUNT=16 ./scripts/get-pull-shark.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/badge-pr-lib.sh
source "${SCRIPT_DIR}/badge-pr-lib.sh"

INFERRED_FULL="$(resolve_owner_repo || true)"
DEFAULT_OWNER="${INFERRED_FULL%%/*}"
DEFAULT_REPO="${INFERRED_FULL#*/}"

OWNER="${1:-${GH_OWNER:-$DEFAULT_OWNER}}"
REPO="${2:-${GH_REPO:-$DEFAULT_REPO}}"
TOKEN="${3:-${GH_TOKEN:-}}"
COUNT="${4:-${PR_COUNT:-2}}"

if [ -z "$OWNER" ] || [ -z "$REPO" ] || [ -z "$TOKEN" ]; then
  echo "Usage: $0 <owner> <repo> <token> [count]" >&2
  echo "Or set GH_OWNER, GH_REPO, GH_TOKEN (and optional PR_COUNT) environment variables." >&2
  exit 1
fi

run_badge_pr_workflow "pull-shark" "$OWNER" "$REPO" "$TOKEN" "$COUNT"
