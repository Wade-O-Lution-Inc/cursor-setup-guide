#!/usr/bin/env bash
# Cursor hook: Block Tab/agent from reading sensitive files (.env*, private keys, credentials).
# Agent guardrail (not a security boundary); prevents accidental exposure of key material.
#
# Event: beforeTabFileRead
# Input:  file path (or JSON payload) on stdin
# Output: exit 0 to allow, exit 1 to block (stderr shown to user; fail-closed)
set -euo pipefail

INPUT="$(cat)"
TRIMMED="${INPUT#"${INPUT%%[![:space:]]*}"}"

if [[ -z "$TRIMMED" ]]; then
  echo '{"permission":"allow"}'
  exit 0
fi

if [[ "$TRIMMED" == [\{\[\"]* ]]; then
  TARGET=""
  if command -v jq >/dev/null 2>&1; then
    TARGET="$(jq -r 'if type == "object" then ((.file_path | select(type == "string")) // (.path | select(type == "string")) // empty) else empty end' <<<"$INPUT" 2>/dev/null || true)"
  elif [[ "$TRIMMED" == \{* ]]; then
    TARGET="$(sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p; s/.*"path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$INPUT")"
    TARGET="${TARGET%%$'\n'*}"
  fi
  if [[ -z "$TARGET" ]]; then
    echo "BLOCKED: Unparseable JSON or missing file_path in beforeTabFileRead input." >&2
    echo '{"permission":"deny","user_message":"Reading file blocked: unparseable hook payload."}'
    exit 1
  fi
else
  TARGET="${TRIMMED%"${TRIMMED##*[![:space:]]}"}"
fi

if [[ "$TARGET" == *\\* ]]; then
  echo "BLOCKED: Backslash or unescaped sequence in file path is not allowed." >&2
  echo '{"permission":"deny","user_message":"Reading file blocked: backslash in file path is not allowed."}'
  exit 1
fi

BLOCKED_PATTERNS=(
  '(^|/)\.env($|\.)'
  '\.key$'
  '\.pem$'
  '\.p12$'
  '\.pfx$'
  'credentials\.json'
  'service[-_]?account.*\.json'
  'id_rsa'
  'id_ed25519'
  'id_ecdsa'
  'id_dsa'
  '(^|/)\.aws/credentials$'
  '(^|/)\.npmrc$'
  '(^|/)\.netrc$'
)

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if grep -qEi "$pattern" <<<"$TARGET"; then
    echo "BLOCKED: Reading sensitive file matching: $pattern" >&2
    echo '{"permission":"deny","user_message":"Reading sensitive file is blocked by repo security policy."}'
    exit 1
  fi
done

echo '{"permission":"allow"}'
exit 0
