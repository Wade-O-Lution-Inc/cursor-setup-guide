# <repo-name>

One-line description of what this repository owns and its primary runtime/stack ([README.md](README.md)).

## Verify commands (run `bash scripts/pre-pr-check.sh`, or these)

- Lint / typecheck: `<lint-and-typecheck-command>`
- Unit / integration tests: `<test-command>`
- Build / render check: `<build-or-render-command>`
- Secret & pre-commit scan: `gitleaks detect --source . --no-git --verbose --redact && pre-commit run --all-files`

## Hard rules (the PR Review Gate rejects on these)

1. **<Hard rule 1 — e.g. version bump / schema migration invariant>:** state the exact files that must change together and the check script that verifies them.
2. **<Hard rule 2 — e.g. adapter / architecture boundary>:** state what layer owns external calls, state, or contracts, and what imports or patterns are forbidden.
3. **<Hard rule 3 — e.g. tenant / environment isolation>:** state protected customer environments, accounts, or files that require explicit sanction before touching.
4. **No secrets, hardcoded credentials, or mutable image tags:** use ExternalSecrets / Secrets Manager / env injection, pin versions or digests, and never commit tokens or `.env` files.
5. **Tests must cover changed behavior and negative cases:** every behavior, template, or guard change requires assertions on output plus failure/negative test cases.

## Repo map

- `src/` (or `app/`, `charts/`) — primary application or service source code.
- `tests/` — unit, integration, and regression test suites.
- `scripts/` — `pre-pr-check.sh` and local verification helpers.
- `docs/` — architecture, operational runbooks, and contract documentation.
- `.github/workflows/` — CI pipelines mirrored by `scripts/pre-pr-check.sh`.

## PR conventions

- Run `bash scripts/pre-pr-check.sh` before opening or updating a PR; include its output summary in the PR description.
- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `chore:`) with a concise subject line (`<= 50` chars).
- Keep diffs surgical: no unrelated formatting, drive-by refactors, or mixed concerns; max PR stack depth is 2.
- Link the tracking Linear issue (`Relates to INF-...`, or `Fixes INF-...` only when all acceptance criteria are met) and state rollout/rollback notes.
- Never use `--no-verify`, `--no-gpg-sign`, or force-push to protected branches.
