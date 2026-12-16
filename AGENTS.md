# cursor-standards

Copy-in repository for Wade-O-Lution Cursor harness standards (`AGENTS.md` template, agent guardrail hooks, Cloud Agent environment bootstrap, and the PR Review Gate prompt) ([README.md](README.md)).

## Verify commands (run `bash scripts/pre-pr-check.sh`, or these)

- File count budget: `test "$(git ls-files | wc -l)" -le 30`
- Line & size budgets: `test "$(wc -l < README.md)" -lt 40 && test "$(wc -l < templates/AGENTS.md)" -ge 30 && test "$(wc -l < templates/AGENTS.md)" -le 60 && test "$(wc -c < skills/integrity-company-context/SKILL.md)" -lt 3072`
- Shell syntax & copy test: `bash -n scripts/*.sh templates/hooks/*.sh templates/cloud-agent/*.sh`
- Full local gate: `bash scripts/pre-pr-check.sh`

## Hard rules (the PR Review Gate rejects on these)

1. **Copy-in only (no global installer):** tracked file count must stay `<= 30`; never reintroduce `bin/cursor-setup` or global installer scripts.
2. **File budgets:** `README.md` must stay `< 40` lines, `templates/AGENTS.md` must stay `30–60` lines with all 4 sections (`Verify commands`, `Hard rules`, `Repo map`, `PR conventions`), and `skills/integrity-company-context/SKILL.md` must stay `< 3 KB`.
3. **Hook safety & fail-closed behavior:** every script in `templates/hooks/*.sh` must use `set -euo pipefail`, avoid `printf ... | grep -q` pipelines (use `<<<` here-strings so `SIGPIPE` never fails open), fail closed on malformed JSON, and pass `scripts/pre-pr-check.sh` (including `block-sensitive-reads.sh` denying `.env*`, private keys, and credential files).
4. **No secrets or credentials:** never commit API keys, tokens, MCP URLs with embedded credentials, or customer-specific secrets in templates, skills, or Cloud Agent scripts.
5. **Tests must assert both allow and deny cases:** any change to `templates/hooks/*.sh` or `scripts/copy-template.sh` must be covered by `scripts/pre-pr-check.sh` with both positive (`allow`) and negative (`deny` / non-zero exit) assertions.

## Repo map

- `README.md` & `WORKFLOW.md` — repo overview, copy instructions, and team PR/agent workflow.
- `templates/` — `AGENTS.md`, `hooks.json`, `hooks/*.sh`, `environment.json`, and `cloud-agent/{install,start}.sh`.
- `skills/integrity-company-context/SKILL.md` — read-only IntegrityKB Company MCP skill.
- `scripts/` — `copy-template.sh` (one-time template copier with version stamp) and `pre-pr-check.sh`.
- `docs/` — `review-gate.md` (PR Review Gate prompt and trigger inventory) and `agent-harness-metrics.md`.

## PR conventions

- Run `bash scripts/pre-pr-check.sh` before opening or updating a PR and paste its output into the PR description.
- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `chore:`) with a concise subject (`<= 50` chars).
- Keep diffs surgical; max PR stack depth is 2; never use `--no-verify` or force-push.
