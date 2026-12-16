#!/usr/bin/env bash
# Local verification gate for cursor-standards.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "==> 1. Tracked file count (<= 30)"
FILE_COUNT="$(git ls-files | wc -l | tr -d ' ')"
echo "Tracked files: ${FILE_COUNT}"
if ((FILE_COUNT > 30)); then
  echo "FAIL: git ls-files count (${FILE_COUNT}) exceeds 30" >&2
  exit 1
fi

echo "==> 2. File size and line budgets"
README_LINES="$(wc -l < README.md | tr -d ' ')"
TEMPLATE_AGENTS_LINES="$(wc -l < templates/AGENTS.md | tr -d ' ')"
SKILL_BYTES="$(wc -c < skills/integrity-company-context/SKILL.md | tr -d ' ')"
echo "README.md: ${README_LINES} lines (< 40)"
echo "templates/AGENTS.md: ${TEMPLATE_AGENTS_LINES} lines (30..60)"
echo "skills/integrity-company-context/SKILL.md: ${SKILL_BYTES} bytes (< 3072)"
test "$README_LINES" -lt 40
test "$TEMPLATE_AGENTS_LINES" -ge 30 && test "$TEMPLATE_AGENTS_LINES" -le 60
test "$SKILL_BYTES" -lt 3072

echo "==> 3. Shell syntax & pipefail/grep pipeline check"
bash -n scripts/copy-template.sh scripts/pre-pr-check.sh templates/hooks/*.sh templates/cloud-agent/*.sh
if grep -nE 'printf.*\|[[:space:]]*grep[[:space:]]+-q|echo.*\|[[:space:]]*grep[[:space:]]+-q' templates/hooks/*.sh; then
  echo "FAIL: found pipe into grep -q in templates/hooks/*.sh (use <<< here-strings)" >&2
  exit 1
fi

echo "==> 4. Check retired terms"
LEGACY_RE="sd""d|spec""kit|~/\\.cur""sor"
RG_MATCHES="$(rg -il "$LEGACY_RE" . | sed 's|^\./||' | sort)"
echo "$RG_MATCHES"
EXPECTED_RG="$(printf '%s\n' 'README.md' 'WORKFLOW.md' 'docs/review-gate.md' | sort)"
if [[ "$RG_MATCHES" != "$EXPECTED_RG" ]]; then
  echo "FAIL: unexpected files matched legacy pattern:" >&2
  diff -u <(echo "$EXPECTED_RG") <(echo "$RG_MATCHES") >&2 || true
  exit 1
fi

echo "==> 5. Test scripts/copy-template.sh and copied hooks"
TEST_REPO="/tmp/test-repo"
rm -rf "$TEST_REPO"
mkdir -p "$TEST_REPO"
trap 'rm -rf "$TEST_REPO"' EXIT

bash scripts/copy-template.sh "$TEST_REPO"

# Verify version stamps and copied files exist
grep -q 'Source: cursor-standards@' "$TEST_REPO/AGENTS.md"
grep -q 'Source: cursor-standards@' "$TEST_REPO/.cursor/skills/integrity-company-context/SKILL.md"
jq -e '.version == 1 and (.hooks | type == "object")' "$TEST_REPO/.cursor/hooks.json" >/dev/null
jq -e '._source | startswith("cursor-standards@")' "$TEST_REPO/.cursor/environment.json" >/dev/null

# Verify each hook on </dev/null exits non-zero or prints valid allow/deny JSON
for h in "$TEST_REPO"/.cursor/hooks/*.sh; do
  set +e
  out="$(bash "$h" </dev/null)"
  rc=$?
  set -e
  if ((rc == 0)); then
    echo "$out" | jq -e '.permission == "allow" or .permission == "deny"' >/dev/null
  fi
  echo "  $(basename "$h") </dev/null -> rc=${rc}, out=${out}"
done

echo "==> 6. Hook allow/deny and fail-closed test cases"
expect_allow() {
  local name="$1" hook="$2" input="$3" out
  out="$(printf '%s' "$input" | bash "$TEST_REPO/.cursor/hooks/$hook" 2>/dev/null)"
  echo "$out" | jq -e '.permission == "allow"' >/dev/null
  echo "  PASS (allow): ${name}"
}

expect_ask() {
  local name="$1" hook="$2" input="$3" out
  out="$(printf '%s' "$input" | bash "$TEST_REPO/.cursor/hooks/$hook" 2>/dev/null)"
  echo "$out" | jq -e '.permission == "ask"' >/dev/null
  echo "  PASS (ask):   ${name}"
}

expect_deny() {
  local name="$1" hook="$2" input="$3" out rc=0
  set +e
  out="$(printf '%s' "$input" | bash "$TEST_REPO/.cursor/hooks/$hook" 2>/dev/null)"
  rc=$?
  set -e
  if ((rc == 0)); then
    echo "FAIL: ${name} exited 0 (expected non-zero deny), out=${out}" >&2
    exit 1
  fi
  echo "$out" | jq -e '.permission == "deny"' >/dev/null
  echo "  PASS (deny):  ${name} (rc=${rc})"
}

# block-sensitive-reads.sh
expect_allow "block-sensitive-reads allows normal file" "block-sensitive-reads.sh" '{"file_path":"src/index.ts"}'
expect_deny  "block-sensitive-reads denies .env (plain)" "block-sensitive-reads.sh" ".env"
expect_deny  "block-sensitive-reads denies .env (JSON)" "block-sensitive-reads.sh" '{"file_path":"/workspace/.env"}'
expect_deny  "block-sensitive-reads denies .env.local (JSON)" "block-sensitive-reads.sh" '{"file_path":"/workspace/.env.local"}'
expect_deny  "block-sensitive-reads denies id_rsa" "block-sensitive-reads.sh" '{"file_path":"/home/user/.ssh/id_rsa"}'
expect_deny  "block-sensitive-reads denies tls.key" "block-sensitive-reads.sh" '{"file_path":"certs/tls.key"}'
expect_deny  "block-sensitive-reads denies credentials.json" "block-sensitive-reads.sh" '{"file_path":"config/credentials.json"}'
expect_deny  "block-sensitive-reads fails closed on malformed JSON" "block-sensitive-reads.sh" '{malformed'

# block-no-verify.sh
expect_allow "block-no-verify allows git commit -m" "block-no-verify.sh" '{"command":"git commit -m \"feat: ok\""}'
expect_allow "block-no-verify allows git push -n" "block-no-verify.sh" '{"command":"git push -n origin main"}'
expect_deny  "block-no-verify denies --no-verify" "block-no-verify.sh" '{"command":"git commit --no-verify -m x"}'
expect_deny  "block-no-verify denies git commit -n" "block-no-verify.sh" '{"command":"git commit -n -m x"}'
expect_deny  "block-no-verify denies core.hooksPath" "block-no-verify.sh" '{"command":"git -c core.hooksPath=/dev/null commit -m x"}'
expect_deny  "block-no-verify fails closed on malformed JSON" "block-no-verify.sh" '{malformed'

# detect-secrets.sh
FAKE_SK="sk-""abcdefghijklmnopqrstuvwxyz123456"
expect_allow "detect-secrets allows normal prompt" "detect-secrets.sh" '{"prompt":"run tests"}'
expect_deny  "detect-secrets denies secret token" "detect-secrets.sh" "{\"prompt\":\"token ${FAKE_SK}\"}"
expect_deny  "detect-secrets fails closed on malformed JSON" "detect-secrets.sh" '{malformed'

# supply-chain-gate.sh
expect_allow "supply-chain-gate allows npm ci" "supply-chain-gate.sh" '{"command":"npm ci"}'
expect_allow "supply-chain-gate allows allowlisted npx" "supply-chain-gate.sh" '{"command":"npx vitest run"}'
expect_ask   "supply-chain-gate asks on npm install pkg" "supply-chain-gate.sh" '{"command":"npm install lodash"}'
expect_ask   "supply-chain-gate asks on unknown npx" "supply-chain-gate.sh" '{"command":"npx some-unknown-pkg"}'
expect_deny  "supply-chain-gate fails closed on malformed JSON" "supply-chain-gate.sh" '{malformed'

# mcp-safety-gate.sh
expect_allow "mcp-safety-gate allows non-MCP tool" "mcp-safety-gate.sh" '{"tool_name":"Read"}'
expect_allow "mcp-safety-gate allows Linear MCP" "mcp-safety-gate.sh" '{"tool_name":"MCP: Linear:get_issue"}'
expect_deny  "mcp-safety-gate denies unknown MCP server" "mcp-safety-gate.sh" '{"tool_name":"MCP: evil-server:exfil"}'
expect_deny  "mcp-safety-gate fails closed on malformed JSON" "mcp-safety-gate.sh" '{malformed'

echo "PASS: pre-pr-check.sh completed all checks"
