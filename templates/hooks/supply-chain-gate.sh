#!/usr/bin/env bash
# Cursor hook: beforeShellExecution
# Gates dependency install and npx commands to prevent supply chain attacks.
# Agent guardrail (not a security boundary); fail-closed on malformed input.
set -euo pipefail

INPUT="$(cat)"
TRIMMED="${INPUT#"${INPUT%%[![:space:]]*}"}"

if [[ -z "$TRIMMED" ]]; then
  echo '{"permission":"allow"}'
  exit 0
fi

if [[ "$TRIMMED" == [\{\[\"]* ]]; then
  COMMAND=""
  if command -v jq >/dev/null 2>&1; then
    COMMAND="$(jq -r 'if type == "object" then ((.command | select(type == "string")) // empty) else empty end' <<<"$INPUT" 2>/dev/null || true)"
  elif [[ "$TRIMMED" == \{* ]]; then
    COMMAND="$(sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$INPUT")"
    COMMAND="${COMMAND%%$'\n'*}"
  fi
  if [[ -z "$COMMAND" ]]; then
    echo "BLOCKED: Unparseable JSON or missing command in beforeShellExecution input." >&2
    echo '{"permission":"deny","user_message":"Shell command blocked: unparseable hook payload."}'
    exit 1
  fi
else
  COMMAND="$TRIMMED"
fi

# Allowlisted npx tools that are safe to run without prompting
NPX_ALLOWLIST="lockfile-lint|scan-compromised|playwright|vitest|eslint|prettier|tsc|vite|shadcn"

# --- Risky flags: re-enabling scripts ---
if grep -qE -- '--ignore-scripts=false|--scripts' <<<"$COMMAND"; then
  echo '{
    "permission": "ask",
    "user_message": "This command re-enables install scripts, which are disabled by .npmrc for supply chain safety. Only allow if you trust all packages.",
    "agent_message": "SUPPLY CHAIN GATE: Install scripts re-enabled. This bypasses a critical supply chain defense. Require explicit user approval."
  }'
  exit 0
fi

# --- npm install with explicit package name = new dependency ---
if grep -qE '(^|[^A-Za-z0-9_-])npm[[:space:]]+(install|add|i)[[:space:]]+[^-]' <<<"$COMMAND"; then
  if grep -qE '(^|[^A-Za-z0-9_-])npm[[:space:]]+(install|add|i)[[:space:]]+(-[a-zA-Z-]+[[:space:]]+)*$' <<<"$COMMAND"; then
    echo '{"permission":"allow"}'
    exit 0
  fi
  echo '{
    "permission": "ask",
    "user_message": "New dependency installation detected. Review the package name for typosquatting or unexpected packages.",
    "agent_message": "SUPPLY CHAIN GATE: This command adds a new dependency. Verify the package name is correct, well-known, and explicitly requested by the user before proceeding."
  }'
  exit 0
fi

# --- npm install with no args (from lockfile) = allow ---
if grep -qE '^[[:space:]]*npm[[:space:]]+(install|ci|i)[[:space:]]*$' <<<"$COMMAND"; then
  echo '{"permission":"allow"}'
  exit 0
fi

# --- yarn/pnpm/bun add = new dependency ---
if grep -qE '(^|[^A-Za-z0-9_-])(yarn|pnpm|bun)[[:space:]]+add[[:space:]]' <<<"$COMMAND"; then
  echo '{
    "permission": "ask",
    "user_message": "New dependency installation via alternate package manager. Review the package name carefully.",
    "agent_message": "SUPPLY CHAIN GATE: Dependency addition via non-npm package manager detected. Verify the package is correct and explicitly requested."
  }'
  exit 0
fi

# --- npx with unknown tool ---
if grep -qE '(^|[[:space:];|&])npx[[:space:]]' <<<"$COMMAND"; then
  if grep -qE "(^|[[:space:];|&])npx[[:space:]]+(--no-install[[:space:]]+)?($NPX_ALLOWLIST)([[:space:]]|$)" <<<"$COMMAND"; then
    echo '{"permission":"allow"}'
    exit 0
  fi
  echo '{
    "permission": "ask",
    "user_message": "npx will download and execute a package. Verify this is a known, trusted tool.",
    "agent_message": "SUPPLY CHAIN GATE: npx execution of a non-allowlisted package. Confirm the package name is correct and the user explicitly requested it."
  }'
  exit 0
fi

echo '{"permission":"allow"}'
exit 0
