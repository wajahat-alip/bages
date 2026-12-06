#!/usr/bin/env bash
# Shared GitHub REST API, JSON, and repository helper library.

# Detect an available, working JSON runtime (jq, python3, python, or node).
# Verifies execution (e.g. avoids Windows Store python3 alias stubs).
detect_json_tool() {
  if command -v jq >/dev/null 2>&1 && jq --version >/dev/null 2>&1; then
    echo "jq"
  elif command -v python3 >/dev/null 2>&1 && python3 --version >/dev/null 2>&1; then
    echo "python3"
  elif command -v python >/dev/null 2>&1 && python --version >/dev/null 2>&1; then
    echo "python"
  elif command -v node >/dev/null 2>&1 && node -v >/dev/null 2>&1; then
    echo "node"
  else
    echo "Error: one of jq, python3, python, or node is required for JSON handling." >&2
    return 1
  fi
}

# Extract a dot-separated field (e.g. "number", "head.sha") from JSON on stdin/arg.
json_get() {
  local json_input="$1"
  local path="$2"
  local tool
  tool="$(detect_json_tool)"

  case "$tool" in
    jq)
      printf '%s' "$json_input" | jq -r ".$path // empty"
      ;;
    python3|python)
      printf '%s' "$json_input" | "$tool" -c '
import json, sys
data = json.load(sys.stdin)
cur = data
for part in sys.argv[1].split("."):
    if isinstance(cur, dict) and part in cur:
        cur = cur[part]
    else:
        cur = None
        break
if cur is not None:
    print(cur if isinstance(cur, str) else json.dumps(cur))
' "$path"
      ;;
    node)
      printf '%s' "$json_input" | node -e '
const fs = require("fs");
const data = JSON.parse(fs.readFileSync(0, "utf8"));
const parts = process.argv[1].split(".");
let cur = data;
for (const p of parts) {
  if (cur && typeof cur === "object" && p in cur) {
    cur = cur[p];
  } else {
    cur = undefined;
    break;
  }
}
if (cur !== undefined && cur !== null) {
  process.stdout.write(typeof cur === "string" ? cur : JSON.stringify(cur));
}
' "$path"
      ;;
  esac
}

# Build a JSON object from alternating key value string arguments.
json_object() {
  local tool
  tool="$(detect_json_tool)"

  case "$tool" in
    jq)
      local args=()
      local expr="{"
      local idx=0
      while [ "$#" -ge 2 ]; do
        local k="$1"
        local v="$2"
        shift 2
        args+=(--arg "k$idx" "$k" --arg "v$idx" "$v")
        if [ "$idx" -gt 0 ]; then expr+=", "; fi
        expr+="(\$k$idx): (\$v$idx)"
        idx=$((idx + 1))
      done
      expr+="}"
      jq -n "${args[@]}" "$expr"
      ;;
    python3|python)
      "$tool" -c '
import json, sys
it = iter(sys.argv[1:])
print(json.dumps(dict(zip(it, it))))
' "$@"
      ;;
    node)
      node -e '
const obj = {};
const args = process.argv.slice(1);
for (let i = 0; i + 1 < args.length; i += 2) {
  obj[args[i]] = args[i + 1];
}
process.stdout.write(JSON.stringify(obj));
' "$@"
      ;;
  esac
}

# Execute a GitHub REST API request without exposing credentials.
# Sets API_STATUS and API_BODY in the caller scope.
github_api() {
  local method="$1"
  local endpoint="$2"
  local payload="${3:-}"
  local token="$4"
  local url="https://api.github.com${endpoint}"
  local tmp_body
  tmp_body="$(mktemp)"

  local curl_args=(
    -sS
    -o "$tmp_body"
    -w "%{http_code}"
    -X "$method"
    -H "Authorization: Bearer ${token}"
    -H "Accept: application/vnd.github+json"
    -H "X-GitHub-Api-Version: 2022-11-28"
    -H "User-Agent: bages-achievements-automation"
  )

  if [ -n "$payload" ]; then
    curl_args+=(-H "Content-Type: application/json" -d "$payload")
  fi

  API_STATUS="$(curl "${curl_args[@]}" "$url")" || {
    rm -f "$tmp_body"
    return 1
  }
  API_BODY="$(cat "$tmp_body")"
  rm -f "$tmp_body"
}

# Fail with a clean GitHub API diagnostic if API_STATUS >= 400.
require_api_ok() {
  local action_desc="$1"
  if [ "${API_STATUS:-0}" -ge 400 ] || [ "${API_STATUS:-0}" -eq 0 ]; then
    local msg
    msg="$(json_get "${API_BODY:-"{}"}" "message" 2>/dev/null || true)"
    echo "Error: ${action_desc} failed (HTTP ${API_STATUS:-unknown})${msg:+: $msg}" >&2
    return 1
  fi
}

# Infer owner/repo from origin remote URL if not explicitly provided.
resolve_owner_repo() {
  local remote_url
  remote_url="$(git remote get-url origin 2>/dev/null || true)"
  if [ -z "$remote_url" ]; then
    return 1
  fi
  # Supports https://github.com/owner/repo(.git) and git@github.com:owner/repo(.git)
  printf '%s' "$remote_url" | sed -E 's#^https?://[^/]+/##; s#^git@[^:]+:##; s#\.git$##'
}
