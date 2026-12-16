#!/usr/bin/env bash
# Cursor hook: Prevent agents from running git commands with --no-verify.
# Agent guardrail (not a security boundary); CI checks remain the server-side backstop.
#
# Event: beforeShellExecution
# Input:  shell command (or JSON payload) on stdin
# Output: exit 0 to allow, exit 1 to block (stderr shown to user; fail-closed)
set -euo pipefail

INPUT="$(cat)"
TRIMMED="${INPUT#"${INPUT%%[![:space:]]*}"}"

if [[ -z "$TRIMMED" ]]; then
  echo '{"permission":"allow"}'
  exit 0
fi

EXTRACTED=""
if [[ "$TRIMMED" == [\{\[\"]* ]]; then
  if command -v jq >/dev/null 2>&1; then
    EXTRACTED="$(jq -r 'if type == "object" then ((.command | select(type == "string")) // empty) else empty end' <<<"$INPUT" 2>/dev/null || true)"
  elif [[ "$TRIMMED" == \{* ]]; then
    EXTRACTED="$(sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$INPUT")"
    EXTRACTED="${EXTRACTED%%$'\n'*}"
  fi
  if [[ -z "$EXTRACTED" ]]; then
    echo "BLOCKED: Unparseable JSON or missing command in beforeShellExecution input." >&2
    echo '{"permission":"deny","user_message":"Shell command blocked: unparseable hook payload."}'
    exit 1
  fi
fi

# Replace JSON whitespace escapes (\n, \r, \t) with spaces before stripping quotes
# and backslashes so trailing "\n" in raw JSON does not glue 'n' onto a flag.
NORMALIZED="$(sed -E 's/\\[nrt]/ /g' <<<"${EXTRACTED:-$INPUT}")"
NORMALIZED="$(sed -z 's/\\\n//g' <<<"$NORMALIZED")"
UNQUOTED="$(tr -d '\\"'\''' <<<"$NORMALIZED")"
UNQUOTED="$(tr '\n\r' '  ' <<<"$UNQUOTED")"

if grep -qE -- '--no-v(e(r(i(f(y(-s(i(g(n(a(t(u(r(e(s)?)?)?)?)?)?)?)?)?)?)?)?)?)?)?([^A-Za-z0-9_-]|$)|--no-g(p(g(-s(i(g(n)?)?)?)?)?)?([^A-Za-z0-9_-]|$)|--(git-dir|work-tree)([^A-Za-z0-9_-]|$)' <<<"$UNQUOTED" \
  || grep -qiE 'core\.hookspath|alias\.|include\.path|includeif\.|(^|[^A-Za-z0-9_])(SKIP|GIT_CONFIG|GIT_CONFIG_GLOBAL|GIT_CONFIG_SYSTEM|GIT_CONFIG_NOSYSTEM|GIT_CONFIG_COUNT|GIT_CONFIG_KEY_[0-9]+|GIT_CONFIG_PARAMETERS|GIT_DIR|GIT_COMMON_DIR|GIT_WORK_TREE|HOME|XDG_CONFIG_HOME)=' <<<"$UNQUOTED"; then
  echo "BLOCKED: --no-verify, --no-gpg-sign, SKIP=, and git hook/config/dir overrides are not allowed." >&2
  echo "Pre-commit hooks must run on all commits." >&2
  echo '{"permission":"deny","user_message":"--no-verify, --no-gpg-sign, SKIP=, and git hook/config/dir overrides are not allowed.","agent_message":"Pre-commit hooks must run on all commits."}'
  exit 1
fi

# Also block -n (or clustered short flags like -an) on git commit, while allowing git push -n.
if grep -qE '(^|[^A-Za-z0-9_-])git.*commit.*[[:space:]]-[A-Za-z]*n[A-Za-z]*([^A-Za-z0-9_-]|$)' <<<"$UNQUOTED"; then
  echo "BLOCKED: git commit -n (--no-verify) is not allowed." >&2
  echo "Pre-commit hooks must run on all commits." >&2
  echo '{"permission":"deny","user_message":"git commit -n (--no-verify) is not allowed.","agent_message":"Pre-commit hooks must run on all commits."}'
  exit 1
fi

echo '{"permission":"allow"}'
exit 0
