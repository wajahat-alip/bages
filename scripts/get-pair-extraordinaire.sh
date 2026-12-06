#!/usr/bin/env bash
# Creates N co-authored branches, opens PRs, and merges them for Pair Extraordinaire.
# Usage:
#   ./scripts/get-pair-extraordinaire.sh <owner> <repo> <token> <count> <coauthor-name> <coauthor-email>
#   GH_TOKEN=... PR_COUNT=1 COAUTHOR_NAME="Friend" COAUTHOR_EMAIL="id+friend@users.noreply.github.com" ./scripts/get-pair-extraordinaire.sh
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
COUNT="${4:-${PR_COUNT:-1}}"
COAUTHOR_NAME="${5:-${COAUTHOR_NAME:-}}"
COAUTHOR_EMAIL="${6:-${COAUTHOR_EMAIL:-}}"

if [ -z "$OWNER" ] || [ -z "$REPO" ] || [ -z "$TOKEN" ] || [ -z "$COAUTHOR_NAME" ] || [ -z "$COAUTHOR_EMAIL" ]; then
  echo "Usage: $0 <owner> <repo> <token> <count> <coauthor-name> <coauthor-email>" >&2
  echo "Or set GH_OWNER, GH_REPO, GH_TOKEN, COAUTHOR_NAME, COAUTHOR_EMAIL (and optional PR_COUNT)." >&2
  exit 1
fi

run_badge_pr_workflow "pair-extraordinaire" "$OWNER" "$REPO" "$TOKEN" "$COUNT" "$COAUTHOR_NAME" "$COAUTHOR_EMAIL"
