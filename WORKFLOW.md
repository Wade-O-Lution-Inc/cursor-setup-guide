# Agent & PR Workflow

## Core loop

1. **Plan mode first** for any change touching more than one Helm chart or more than one repository. Agree on the scope, contract boundaries, and verification commands before writing code.
2. **Implement and verify locally:** the agent implements the change, runs `scripts/pre-pr-check.sh`, and fixes every failure locally before opening a PR. **No PR without a clean local check.**
3. **Self-review before requesting review:** read the full `git diff` yourself, verify that `AGENTS.md` hard rules are satisfied, and confirm that no unrelated files or formatting drift were included before requesting review.
4. **Cloud Agents** handle long runs, branch rebases, and CI fix loops. Hand off self-contained tasks with explicit verification commands.
5. **Max PR stack depth is 2.** Keep PRs small and independent whenever possible; never stack deeper than 2 branches (`base <- PR 1 <- PR 2`).
6. **Stale PRs (>48h):** any open PR that has been waiting more than 48 hours gets a note in `#integrity-software` stating the PR link and the exact blocker.

## Known gate bug INF-61

The PR Review Gate can leave its old `CHANGES_REQUESTED` review in place after the fix is pushed; until fixed, a maintainer dismisses the stale review manually after confirming the fix (via GitHub UI or `gh api -X PUT repos/<owner>/<repo>/pulls/<n>/reviews/<numeric_review_id>/dismissals -f message="Superseded by fix"`).

## Stop using the old installer

Stop running `./bin/cursor-setup install-global` or `./bin/cursor-setup refresh-global`. Every repo now owns its own `AGENTS.md` and `.cursor/` files directly via `scripts/copy-template.sh`.

Anyone who previously ran the old installer should remove the global entries it wrote:

- `~/.cursor/hooks.json`
- `~/.cursor/hooks/route-skills-before-prompt.sh`
- `~/.cursor/hooks/sdd-specify-preflight.sh`
- `~/.cursor/hooks/workspace-skill-router.sh`
- `~/.cursor/hooks/workspace-skill-router.test.sh`
- `~/.cursor/rules/compact-handoff.mdc`
- `~/.cursor/rules/design-pattern-guardrails.mdc`
- `~/.cursor/rules/git-safety.mdc`
- `~/.cursor/rules/mixed-concern-guardrail.mdc`
- `~/.cursor/rules/multi-repo-workspace.mdc`
- `~/.cursor/rules/platform-inheritance.mdc`
- `~/.cursor/rules/skill-routing-mandate.mdc`
- `~/.cursor/rules/supply-chain-defense.mdc`
- `~/.cursor/rules/team-topologies-review-loop.mdc`
- `~/.cursor/skills/<stub>/SKILL.md` pointer stubs installed by `cursor-setup`: `speckit-specify`, `speckit-clarify`, `speckit-plan`, `speckit-tasks`, `speckit-analyze`, `speckit-implement`, `speckit-confidence`, `speckit-confidence-improve`, `notion-integration`, `overengineering-audit`, `overengineering-review`, `skill-supply-chain-review`, `session-handoff` (plus `~/.cursor/sdd-orchestrator-ctl` if cloned for SDD).

One-liner cleanup:

```bash
rm -f ~/.cursor/hooks.json \
  ~/.cursor/hooks/{route-skills-before-prompt.sh,sdd-specify-preflight.sh,workspace-skill-router.sh,workspace-skill-router.test.sh} \
  ~/.cursor/rules/{compact-handoff,design-pattern-guardrails,git-safety,mixed-concern-guardrail,multi-repo-workspace,platform-inheritance,skill-routing-mandate,supply-chain-defense,team-topologies-review-loop}.mdc
```
