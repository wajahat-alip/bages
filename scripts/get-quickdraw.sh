#!/usr/bin/env bash
# Opens an issue and immediately closes it to earn the Quickdraw achievement.
# Usage:
#   ./scripts/get-quickdraw.sh <owner> <repo> <token>
#   GH_TOKEN=... ./scripts/get-quickdraw.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/github-api.sh
source "${SCRIPT_DIR}/github-api.sh"

INFERRED_FULL="$(resolve_owner_repo || true)"
DEFAULT_OWNER="${INFERRED_FULL%%/*}"
DEFAULT_REPO="${INFERRED_FULL#*/}"

OWNER="${1:-${GH_OWNER:-$DEFAULT_OWNER}}"
REPO="${2:-${GH_REPO:-$DEFAULT_REPO}}"
TOKEN="${3:-${GH_TOKEN:-}}"

if [ -z "$OWNER" ] || [ -z "$REPO" ] || [ -z "$TOKEN" ]; then
  echo "Usage: $0 <owner> <repo> <token>" >&2
  echo "Or set GH_OWNER, GH_REPO, GH_TOKEN environment variables." >&2
  exit 1
fi

echo "Opening issue in ${OWNER}/${REPO}..."
ISSUE_PAYLOAD="$(json_object \
  "title" "Quickdraw achievement check" \
  "body" "Opened and closed automatically within seconds to unlock Quickdraw.")"

github_api POST "/repos/${OWNER}/${REPO}/issues" "$ISSUE_PAYLOAD" "$TOKEN"
require_api_ok "Creating Quickdraw issue"

ISSUE_NUMBER="$(json_get "$API_BODY" "number")"
if [ -z "$ISSUE_NUMBER" ]; then
  echo "Error: failed to parse issue number from GitHub response." >&2
  exit 1
fi

echo "Created issue #${ISSUE_NUMBER} — closing immediately..."
CLOSE_PAYLOAD="$(json_object "state" "closed" "state_reason" "completed")"
github_api PATCH "/repos/${OWNER}/${REPO}/issues/${ISSUE_NUMBER}" "$CLOSE_PAYLOAD" "$TOKEN"
require_api_ok "Closing Quickdraw issue #${ISSUE_NUMBER}"

echo "Done! Issue #${ISSUE_NUMBER} opened and closed. Quickdraw should appear within 24 hours."
