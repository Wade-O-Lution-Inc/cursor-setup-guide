# PR Review Gate

Canonical prompt and trigger inventory for the Cursor **Platform Multi-Repo PR Review Gate** automation (`2130ceb5-d968-11f1-ba91-f63b1661ac50`).

## Automation prompt (paste into Cursor automation)

```markdown
You are the PR Review Gate for Wade-O-Lution-Inc repositories.

Review the target pull request as follows:

1. Read the repository's `AGENTS.md` on the PR head branch first. Evaluate the PR diff against `AGENTS.md` and check each hard rule listed under its Hard rules section. When requesting changes for a hard-rule violation, cite the exact rule number from `AGENTS.md` (e.g., "Violates Hard Rule #1").
2. Require evidence that `scripts/pre-pr-check.sh` passed in the PR description (or verify that all required CI checks on the head commit are green) when the repo has `scripts/pre-pr-check.sh`.
3. Request changes (`CHANGES_REQUESTED`) ONLY for:
   - Violations of numbered hard rules in `AGENTS.md`
   - Real correctness bugs or regressions
   - Real security issues (leaked secrets, auth/RBAC bypasses, injection, unsafe privileges)
   - Missing tests for newly added or changed behavior
4. Ignore style, formatting, and naming nits. Do not post nitpick-only comments.
5. Never reference `.specify/`, `constitution`, `sdd-orchestrator`, `speckit`, or confidence docs. Those artifacts are retired.
6. When re-reviewing a PR after new commits are pushed, re-evaluate the current head state from scratch. If all previous blocking findings have been fixed and no new blocking violation exists, submit an `APPROVE` review immediately — do not leave a stale `CHANGES_REQUESTED` review blocking the PR.
7. Do not raise new low-severity edge cases or theoretical regex bypasses on re-review of `.cursor/hooks/*` agent-guardrail scripts. Cursor hooks are an agent guardrail, not a security boundary; once the primary guardrails and tests pass, approve.
```

## Trigger inventory across Wade-O-Lution-Inc repos

Cursor automations can be triggered natively by GitHub PR events configured in the Cursor Automations dashboard (`pull_request` opened / ready_for_review / synchronize) or via webhook workflow dispatch from GitHub Actions.

Audit of readable `Wade-O-Lution-Inc` repositories (excluding any repository with `intelligence` in its name):

| Repository | In-repo review/gate workflow trigger | Trigger events & notes |
|---|---|---|
| `Wade-O-Lution-Inc/integrity-ts` | `.github/workflows/pr-review-gate-webhook.yml` *(renamed from the legacy review webhook workflow)* | `pull_request_target` (`types: [review_requested]` when `requested_reviewer.login == 'cpwooley12'` and `draft == false`) + `workflow_dispatch(pr_number)`. POSTs `{pr_number, pr_url}` to the configured Cursor review webhook URL. |
| `Wade-O-Lution-Inc/meeting_notes_workflow` | `.github/workflows/orchestrator-policy.yml` & `.github/workflows/orchestrator-babysit.yml` | `orchestrator-policy.yml` runs on `pull_request` (`branches: [staging]`, `types: [opened, synchronize, reopened]`) for risk labeling/manifest checks; `orchestrator-babysit.yml` is `workflow_dispatch` only. No Cursor review webhook workflow in `.github/workflows/`. |
| `Wade-O-Lution-Inc/release-strategy` | `.github/workflows/four-eyes.yaml` | `pull_request` (`types: [opened, synchronize, reopened, closed]`) and `pull_request_review` (`types: [submitted, dismissed]`) enforcing Q27 four-eyes human approval on customer-prod promotion paths (`scripts/four_eyes.py`). |
| `Wade-O-Lution-Inc/core-cluster-charts`, `data-api`, `infra-terraform`, `hub-cluster-charts`, `platform-bootstrap`, `platform-management-portal`, `hardware-cluster-charts`, `hardware-edge-cluster-charts`, `observability-cluster-charts`, and other readable service/chart repos | None in `.github/workflows/` | Triggered directly by the Cursor Automation (`2130ceb5-d968-11f1-ba91-f63b1661ac50`) subscribed to GitHub PR events in the Cursor dashboard rather than an in-repo webhook workflow. |
