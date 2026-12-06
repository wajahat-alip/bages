#!/usr/bin/env bash
# Shared branch, commit, pull request, and merge workflow engine
# for Pull Shark and Pair Extraordinaire achievements.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/github-api.sh
source "${SCRIPT_DIR}/github-api.sh"

ASKPASS_SCRIPT=""

cleanup_askpass() {
  if [ -n "$ASKPASS_SCRIPT" ] && [ -f "$ASKPASS_SCRIPT" ]; then
    rm -f "$ASKPASS_SCRIPT"
  fi
}

# Configure an ephemeral GIT_ASKPASS script so tokens never appear in .git/config or argv.
setup_git_askpass() {
  local token="$1"
  ASKPASS_SCRIPT="$(mktemp)"
  chmod 700 "$ASKPASS_SCRIPT"
  cat > "$ASKPASS_SCRIPT" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  *Username*) printf '%s\n' "x-access-token" ;;
  *) printf '%s\n' "${GH_GIT_ASKPASS_TOKEN}" ;;
esac
EOF
  export GH_GIT_ASKPASS_TOKEN="$token"
  export GIT_ASKPASS="$ASKPASS_SCRIPT"
  export GIT_TERMINAL_PROMPT=0
  trap cleanup_askpass EXIT
}

# Run git overriding credential.helper so GIT_ASKPASS with GH_PAT is always used.
git_with_pat() {
  git -c "credential.helper=" "$@"
}

# Ensure git user.name and user.email exist (especially in CI runners).
ensure_git_identity() {
  local token="$1"
  local configured_name="${GIT_USER_NAME:-$(git config user.name || true)}"
  local configured_email="${GIT_USER_EMAIL:-$(git config user.email || true)}"

  if [ -z "$configured_name" ] || [ -z "$configured_email" ]; then
    if github_api GET "/user" "" "$token" && [ "$API_STATUS" -eq 200 ]; then
      local login uid
      login="$(json_get "$API_BODY" "login")"
      uid="$(json_get "$API_BODY" "id")"
      if [ -z "$configured_name" ] && [ -n "$login" ]; then
        configured_name="$login"
      fi
      if [ -z "$configured_email" ] && [ -n "$uid" ] && [ -n "$login" ]; then
        configured_email="${uid}+${login}@users.noreply.github.com"
      fi
    fi
  fi

  if [ -z "$configured_name" ] || [ -z "$configured_email" ]; then
    echo "Error: git user.name and user.email are required. Set GIT_USER_NAME and GIT_USER_EMAIL or use a valid PAT." >&2
    exit 1
  fi

  git config user.name "$configured_name"
  git config user.email "$configured_email"
}

detect_default_branch() {
  local owner="$1"
  local repo="$2"
  local token="$3"
  local branch=""

  branch="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@' || true)"
  if [ -z "$branch" ]; then
    if github_api GET "/repos/${owner}/${repo}" "" "$token" && [ "$API_STATUS" -eq 200 ]; then
      branch="$(json_get "$API_BODY" "default_branch")"
    fi
  fi
  echo "${branch:-main}"
}

merge_pr_with_retry() {
  local owner="$1"
  local repo="$2"
  local token="$3"
  local pr_number="$4"
  local commit_title="$5"
  local head_sha="$6"
  local payload
  payload="$(json_object "commit_title" "$commit_title" "sha" "$head_sha" "merge_method" "merge")"

  local attempt
  for attempt in 1 2 3 4 5; do
    github_api PUT "/repos/${owner}/${repo}/pulls/${pr_number}/merge" "$payload" "$token"
    if [ "$API_STATUS" -ge 200 ] && [ "$API_STATUS" -lt 300 ]; then
      return 0
    fi
    # GitHub can return 405/409 briefly while computing PR mergeability right after creation.
    if [ "$attempt" -lt 5 ] && { [ "$API_STATUS" -eq 405 ] || [ "$API_STATUS" -eq 409 ]; }; then
      sleep 2
      continue
    fi
    require_api_ok "Merging PR #${pr_number}"
  done
}

run_badge_pr_workflow() {
  local mode="$1"
  local owner="$2"
  local repo="$3"
  local token="$4"
  local count="$5"
  local coauthor_name="${6:-}"
  local coauthor_email="${7:-}"
  local delete_branches="${DELETE_BRANCHES:-true}"

  if ! [[ "$count" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: count must be a positive integer (got '$count')." >&2
    exit 1
  fi

  git rev-parse --git-dir >/dev/null 2>&1 || {
    echo "Error: run this script from inside the cloned repository." >&2
    exit 1
  }

  setup_git_askpass "$token"
  ensure_git_identity "$token"

  local author_email author_email_lc coauthor_email_lc
  author_email="$(git config user.email)"
  author_email_lc="$(printf '%s' "$author_email" | tr '[:upper:]' '[:lower:]')"
  coauthor_email_lc="$(printf '%s' "$coauthor_email" | tr '[:upper:]' '[:lower:]')"

  if [ "$mode" = "pair-extraordinaire" ]; then
    if [ -z "$coauthor_name" ] || [ -z "$coauthor_email" ]; then
      echo "Error: co-author name and email are required for Pair Extraordinaire." >&2
      exit 1
    fi
    if [ "$coauthor_email_lc" = "$author_email_lc" ]; then
      echo "Error: co-author email ($coauthor_email) must differ from commit author email ($author_email)." >&2
      echo "GitHub does not count self-co-authored commits toward Pair Extraordinaire." >&2
      exit 1
    fi
  fi

  local default_branch
  default_branch="$(detect_default_branch "$owner" "$repo" "$token")"
  echo "Repository: ${owner}/${repo} (default branch: ${default_branch})"
  echo "Mode: ${mode} | Count: ${count} | Delete branches: ${delete_branches}"

  local log_file pr_title_prefix pr_body commit_prefix
  if [ "$mode" = "pair-extraordinaire" ]; then
    log_file="logs/pair-extraordinaire-log.txt"
    pr_title_prefix="Pair Extraordinaire"
    pr_body="Automated co-authored PR for the Pair Extraordinaire achievement."
    commit_prefix="chore(pair-extraordinaire): automated run"
    echo "Co-author: ${coauthor_name} <${coauthor_email}>"
  else
    log_file="logs/pull-shark-log.txt"
    pr_title_prefix="Pull Shark"
    pr_body="Automated PR for the Pull Shark achievement."
    commit_prefix="chore(pull-shark): automated run"
  fi

  mkdir -p "$(dirname "$log_file")"

  local i branch timestamp pr_payload pr_number head_sha
  for i in $(seq 1 "$count"); do
    timestamp="$(date -u +%Y%m%d%H%M%S)"
    branch="${mode}-${timestamp}-${i}-$RANDOM"

    echo ""
    echo "[$i/$count] Syncing ${default_branch} and creating branch ${branch}..."
    git_with_pat fetch origin "$default_branch" -q
    git checkout -B "$default_branch" "origin/${default_branch}" -q
    git checkout -b "$branch" -q

    printf '%s #%s - %s UTC\n' "$pr_title_prefix" "$i" "$(date -u '+%Y-%m-%d %H:%M:%S')" >> "$log_file"
    git add "$log_file"

    if [ "$mode" = "pair-extraordinaire" ]; then
      git commit -q -m "${commit_prefix} #${i}

Co-authored-by: ${coauthor_name} <${coauthor_email}>"
    else
      git commit -q -m "${commit_prefix} #${i}"
    fi

    git_with_pat push -q origin "$branch"

    pr_payload="$(json_object \
      "title" "${pr_title_prefix} #${i}" \
      "head" "$branch" \
      "base" "$default_branch" \
      "body" "$pr_body")"

    github_api POST "/repos/${owner}/${repo}/pulls" "$pr_payload" "$token"
    require_api_ok "Creating PR for branch ${branch}"

    pr_number="$(json_get "$API_BODY" "number")"
    head_sha="$(json_get "$API_BODY" "head.sha")"
    if [ -z "$pr_number" ] || [ -z "$head_sha" ]; then
      echo "Error: failed to parse PR number or head SHA from GitHub response." >&2
      exit 1
    fi

    echo "Opened PR #${pr_number} — merging..."
    merge_pr_with_retry "$owner" "$repo" "$token" "$pr_number" "Merge ${pr_title_prefix} #${i}" "$head_sha"
    echo "Merged PR #${pr_number}"

    if [ "$delete_branches" = "true" ]; then
      github_api DELETE "/repos/${owner}/${repo}/git/refs/heads/${branch}" "" "$token" || true
      git branch -D "$branch" >/dev/null 2>&1 || true
    fi

    git_with_pat fetch origin "$default_branch" -q
    git checkout -B "$default_branch" "origin/${default_branch}" -q
  done

  echo ""
  echo "Done! Merged ${count} PR(s) for ${mode}. Achievements typically update within 24 hours."
}
