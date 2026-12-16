#!/usr/bin/env bash
# Copy cursor-standards templates into <target-repo> once and stamp a version header.
# No live link, no symlinks, no global install.
set -euo pipefail

if [[ $# -ne 1 || -z "${1:-}" || "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "Usage: $0 <target-repo>" >&2
  exit 1
fi

TARGET_REPO="$1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STANDARDS_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TEMPLATES_DIR="$STANDARDS_ROOT/templates"
SKILLS_DIR="$STANDARDS_ROOT/skills"

VERSION_SHA="$(git -C "$STANDARDS_ROOT" rev-parse --short=12 HEAD 2>/dev/null || echo "unknown")"
STAMP_DATE="$(date -u '+%Y-%m-%d')"
STAMP_TEXT="cursor-standards@${VERSION_SHA} (${STAMP_DATE})"

mkdir -p \
  "$TARGET_REPO/.cursor/hooks" \
  "$TARGET_REPO/.cursor/cloud-agent" \
  "$TARGET_REPO/.cursor/skills/integrity-company-context"

stamp_sh() {
  local src="$1" dst="$2"
  {
    head -n 1 "$src"
    echo "# Source: ${STAMP_TEXT}"
    tail -n +2 "$src"
  } >"$dst"
  chmod +x "$dst"
}

stamp_md() {
  local src="$1" dst="$2"
  if [[ "$(head -n 1 "$src")" == "---" ]]; then
    awk -v stamp="<!-- Source: ${STAMP_TEXT} -->" '
      NR==1 { print; next }
      !done && /^---$/ { print; print stamp; done=1; next }
      { print }
    ' "$src" >"$dst"
  else
    {
      echo "<!-- Source: ${STAMP_TEXT} -->"
      cat "$src"
    } >"$dst"
  fi
}

stamp_json() {
  local src="$1" dst="$2"
  if command -v jq >/dev/null 2>&1; then
    jq --arg s "$STAMP_TEXT" '. + {"_source": $s}' "$src" >"$dst"
  else
    cp "$src" "$dst"
  fi
}

# 1. AGENTS.md (do not overwrite an existing customized AGENTS.md unless absent)
if [[ ! -f "$TARGET_REPO/AGENTS.md" ]]; then
  stamp_md "$TEMPLATES_DIR/AGENTS.md" "$TARGET_REPO/AGENTS.md"
fi

# 2. .cursor/hooks.json and .cursor/hooks/*.sh
cp "$TEMPLATES_DIR/hooks.json" "$TARGET_REPO/.cursor/hooks.json"
for hook in \
  block-no-verify.sh \
  detect-secrets.sh \
  block-sensitive-reads.sh \
  supply-chain-gate.sh \
  mcp-safety-gate.sh; do
  stamp_sh "$TEMPLATES_DIR/hooks/$hook" "$TARGET_REPO/.cursor/hooks/$hook"
done

# 3. .cursor/environment.json and .cursor/cloud-agent/{install,start}.sh
stamp_json "$TEMPLATES_DIR/environment.json" "$TARGET_REPO/.cursor/environment.json"
stamp_sh "$TEMPLATES_DIR/cloud-agent/install.sh" "$TARGET_REPO/.cursor/cloud-agent/install.sh"
stamp_sh "$TEMPLATES_DIR/cloud-agent/start.sh" "$TARGET_REPO/.cursor/cloud-agent/start.sh"

# 4. .cursor/skills/integrity-company-context/SKILL.md
stamp_md "$SKILLS_DIR/integrity-company-context/SKILL.md" "$TARGET_REPO/.cursor/skills/integrity-company-context/SKILL.md"

echo "Copied cursor-standards (${STAMP_TEXT}) into ${TARGET_REPO}"
