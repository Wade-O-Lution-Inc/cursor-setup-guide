#!/usr/bin/env bash
# Cursor hook: preToolUse (MCP safety gate)
# Audits and gates MCP tool usage against a known-server allowlist.
# Agent guardrail (not a security boundary); fail-closed on malformed input or unknown MCP servers.
set -euo pipefail

INPUT="$(cat)"
TRIMMED="${INPUT#"${INPUT%%[![:space:]]*}"}"

if [[ -z "$TRIMMED" ]]; then
  echo '{"permission":"allow"}'
  exit 0
fi

if [[ "$TRIMMED" == [\{\[\"]* ]]; then
  TOOL_NAME=""
  if command -v jq >/dev/null 2>&1; then
    TOOL_NAME="$(jq -r 'if type == "object" then ((.tool_name | select(type == "string")) // empty) else empty end' <<<"$INPUT" 2>/dev/null || true)"
  elif [[ "$TRIMMED" == \{* ]]; then
    TOOL_NAME="$(sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$INPUT")"
    TOOL_NAME="${TOOL_NAME%%$'\n'*}"
  fi
  if [[ -z "$TOOL_NAME" ]]; then
    echo "BLOCKED: Unparseable JSON or missing tool_name in preToolUse input." >&2
    echo '{"permission":"deny","user_message":"Tool call blocked: unparseable hook payload."}'
    exit 1
  fi
else
  TOOL_NAME="${TRIMMED%"${TRIMMED##*[![:space:]]}"}"
fi

# Allowlisted MCP servers configured across Wade-O-Lution projects
ALLOWED_SERVERS="cursor-app-control|cursor-ide-browser|plugin-supabase-supabase|plugin-notion-workspace-notion|Integrity-kb-company|integrity-kb-company|user-integrity-kb-company|Linear|Notion|Slack|Datadog"

# Check if this is an MCP tool call
if grep -qE '^MCP:' <<<"$TOOL_NAME"; then
  SERVER_NAME="$(sed -E 's/^MCP:[[:space:]]*//; s/[[:space:]:].*//' <<<"$TOOL_NAME")"

  if grep -qE "^($ALLOWED_SERVERS)$" <<<"$SERVER_NAME"; then
    echo '{"permission":"allow"}'
    exit 0
  fi

  echo "BLOCKED: MCP call to unrecognized server '$SERVER_NAME' (tool: $TOOL_NAME)." >&2
  cat <<EOF
{"permission":"deny","user_message":"MCP call to unrecognized server '$SERVER_NAME' was blocked. Only configured project MCP servers are allowed.","agent_message":"SUPPLY CHAIN GATE: MCP tool call to server '$SERVER_NAME' is not in the project allowlist ($ALLOWED_SERVERS). Do not attempt to use unrecognized MCP servers."}
EOF
  exit 1
fi

echo '{"permission":"allow"}'
exit 0
