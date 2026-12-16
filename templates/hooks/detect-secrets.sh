#!/usr/bin/env bash
# Cursor hook: Scan agent prompts/outputs for leaked secrets before submission.
# Agent guardrail (not a security boundary); blocks if known secret patterns are detected.
#
# Event: beforeSubmitPrompt
# Input:  prompt text (or JSON payload) on stdin
# Output: exit 0 to allow, exit 1 to block (stderr shown to user; fail-closed)
set -euo pipefail

INPUT="$(cat)"
TRIMMED="${INPUT#"${INPUT%%[![:space:]]*}"}"

if [[ -z "$TRIMMED" ]]; then
  echo '{"continue":true,"permission":"allow"}'
  exit 0
fi

if [[ "$TRIMMED" == [\{\[\"]* ]]; then
  PROMPT_TEXT=""
  if command -v jq >/dev/null 2>&1; then
    PROMPT_TEXT="$(jq -r 'if type == "object" then ((.prompt | select(type == "string")) // (.text | select(type == "string")) // empty) else empty end' <<<"$INPUT" 2>/dev/null || true)"
  elif [[ "$TRIMMED" == \{* ]]; then
    PROMPT_TEXT="$(sed -n 's/.*"prompt"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p; s/.*"text"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$INPUT")"
    PROMPT_TEXT="${PROMPT_TEXT%%$'\n'*}"
  fi
  if [[ -z "$PROMPT_TEXT" ]]; then
    echo "BLOCKED: Unparseable JSON or missing prompt in beforeSubmitPrompt input." >&2
    echo '{"continue":false,"permission":"deny","user_message":"Prompt blocked: unparseable hook payload."}'
    exit 1
  fi
fi

PATTERNS=(
  'sk-[a-zA-Z0-9]{20,}'
  'ghp_[a-zA-Z0-9]{36}'
  'AKIA[A-Z0-9]{16}'
  'xoxb-[0-9]+-[a-zA-Z0-9]+'
  'xoxp-[0-9]+-[a-zA-Z0-9]+'
  'eyJhbGciOi[a-zA-Z0-9_-]+\.[a-zA-Z0-9_-]+\.[a-zA-Z0-9_-]+'
  'secret_[a-zA-Z0-9-]{20,}'
  'Bearer [a-zA-Z0-9_-]{20,}'
)

for pattern in "${PATTERNS[@]}"; do
  if grep -qEi "$pattern" <<<"$INPUT"; then
    echo "BLOCKED: Potential secret detected matching pattern: $pattern" >&2
    echo "Remove secrets before submitting to the agent." >&2
    echo '{"continue":false,"permission":"deny","user_message":"Potential secret detected in prompt. Remove secrets before submitting."}'
    exit 1
  fi
done

echo '{"continue":true,"permission":"allow"}'
exit 0
