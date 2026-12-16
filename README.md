# Cursor Standards

Small copy-in standards repo for Wade-O-Lution product repositories: `AGENTS.md` skeleton, agent guardrail hooks, Cloud Agent environment bootstrap, and the PR Review Gate prompt.

> **History:** This repo replaced `cursor-setup-guide` and the SDD/Spec Kit stack; there is no global `~/.cursor` installer or live sync link.

## Contents

- `WORKFLOW.md` — team agent and PR workflow.
- `templates/AGENTS.md` — 4-section `AGENTS.md` skeleton (verify commands, hard rules, repo map, PR conventions).
- `templates/hooks.json` & `templates/hooks/*.sh` — Cursor hooks v1 guardrail scripts (`block-no-verify.sh`, `detect-secrets.sh`, `block-sensitive-reads.sh`, `supply-chain-gate.sh`, `mcp-safety-gate.sh`).
- `templates/environment.json` & `templates/cloud-agent/{install,start}.sh` — pinned, idempotent Cloud Agent setup.
- `skills/integrity-company-context/SKILL.md` — read-only IntegrityKB Company MCP skill.
- `docs/review-gate.md` — canonical PR Review Gate automation prompt and trigger inventory.
- `docs/agent-harness-metrics.md` — Review Gate first-pass approval tracking table.

## How to copy a template into a repo

Run the one-time copy script against your target repository checkout:

```bash
./scripts/copy-template.sh /path/to/target-repo
```

This copies the templates into `/path/to/target-repo` once and stamps each copied file with the source commit SHA from this repo. Edit `AGENTS.md` and `.cursor/` in the target repo directly and commit them there.

## Guardrail scope

Cursor hooks in `templates/hooks/` are an **agent guardrail, not a security boundary**. They catch accidental `--no-verify`, secret leaks in prompts, sensitive file reads, unapproved package installs, and unknown MCP servers during local and Cloud Agent turns; CI checks and branch protection remain the server-side enforcement boundary.
