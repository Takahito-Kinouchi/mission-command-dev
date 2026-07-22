---
name: sop
description: Defines the Standard Operating Procedure (SOP) — the AI's own default working method for taking a work item from acceptance through implementation to a human-ratified result, including quality gates and escalation triggers. Use when picking up a new task or work item, when defining a default development workflow for an AI agent, when someone asks "what's our SOP", "what are the quality gates", "when should the agent escalate", or "what's the standard path from a ticket to a merged change".
---

# Standard Operating Procedure (SOP)

## What this is

SOP is the AI's own working method — the default way it moves a work item from "accepted" to "ratified by a human," filling the delegated region between the human's intent and the human's final decision (see the three points in the **mission-command** skill). Where **roe** is what the human forbids, SOP is what the AI does by default when no special instruction says otherwise. The AI owns and may improve its own SOP; it may not touch ROE (see the **roe** skill's authoring rule).

## The default procedure

1. **Make progress visible first.** The very first action on picking up a work item is to mark it as in-progress (so parallel agents — human or AI — don't double-start the same item) and post a short start note: who/what, which branch, the intended scope, and how to resume if the work is interrupted. Only after that, plan.
2. **Isolate the work.** Use a dedicated branch (and, where supported, an isolated working copy such as a worktree) so parallel work items don't collide. Install dependencies before running anything so failures are attributable to the change, not the environment.
3. **Delegate implementation to subagents.** Don't implement directly in the orchestrating context — dispatch the work. See the **subagent-driven-development** skill for the mechanics and model-routing.
4. **Use advance-approval gates for low-reversibility or subjective areas.** Get human sign-off on a mockup or plan _before_ building, not after: UI changes get a mockup or screenshot approved first; data-model/schema changes, public API contracts, and user-facing copy get their shape approved before implementation starts. This is a human ratification step embedded mid-procedure, not just at the end — it's cheap to redo a mockup and expensive to redo a shipped schema.
5. **Simplify before review.** Run a simplification pass over the changed code before sending it to review — don't make a reviewer's first pass also be the cleanup pass.
6. **Check test coverage for adequacy, not for a percentage.** Coverage numbers are a signal, not a hard threshold. The judgment of "are there untested branches, or unexercised UI paths, that matter here" is made by the AI as part of finishing the work, not deferred to a coverage gate.
7. **Scan for secrets before committing.** Use conventional commit message formatting. Keep internal session or tooling URLs out of commit messages — commit messages outlive the tooling that generated them.
8. **Run review agents locally before pushing.** A code-review agent and a security-review agent should both run before the change is pushed — these are AI subagents and typically have no CI runner of their own. Apply every finding that is confirmed or plausible; only a finding that's actively refuted needs no change. Don't defer findings to "later." If review turns up a pre-existing bug unrelated to the current change: fix it in-scope if it's small, otherwise file a tracked follow-up — "do nothing" is not an acceptable outcome for a known bug.
9. **Rebase onto the latest mainline and resolve conflicts locally**, then rerun the quality gates so they're green in the actual post-merge state, not just against a stale base.
10. **Open a change (e.g. a pull request)** that closes its work item, updates any shared domain glossary or shared documentation affected by the change in the _same_ change (not a follow-up), and records the review findings from step 8 in the change description as a review-report section. Move the work item to in-review.
11. **Pass the human ratification gate.** The AI must not self-merge or otherwise self-finalize. Final incorporation always passes one human vote (see the **mission-command** skill's two guarantee devices).

## Quality gates

Keep local and CI execution of gates identical wherever possible, so a gate failure never appears for the first time in CI. Key by change type:

| Change type                                   | Gates                                                                                                                                                                |
| --------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Docs-only                                     | secret scan + markdown link/lint check                                                                                                                               |
| Code                                          | secret scan + linter + typechecker + test runner + dependency/vulnerability scan + simplification pass + code-review agent + security-review agent                   |
| Migrations / schema / other high-impact paths | everything in "code," plus a destructive-operation guard (e.g. blocking unreviewed destructive SQL) and mandatory human ratification on the affected protected paths |

The AI-subagent gates — simplification, code-review, security-review — typically have no CI runner. They are guaranteed instead by (a) running them locally before every push, and (b) the review-report section required in the change description at step 10, which makes their absence visible to the human at ratification time.

## Escalation

Stop and hand back to a human when:

- A ROE line would be crossed, or the work has reached an irreversible/tightly-coupled operation (see the **roe** skill).
- The order's intent is ambiguous and can't be resolved by reasonable inference.
- There's a repeated CI failure or the AI is stuck in a loop — bound this explicitly (e.g. stop after a small fixed number of consecutive failures on the same gate) rather than retrying indefinitely.
- A genuine value judgment is required — the measurable indicators are tied and the choice must come from outside them (see the **mission-command** skill).

**Form of escalation:** mark the work item as awaiting a human decision, post a structured question — the concrete options plus a recommended default — and then stop. Resume only once the human has answered.

## Autonomy manners

- **On ambiguity mid-execution, form a hypothesis and proceed** rather than immediately bouncing a question back to the human — unless one of the escalation triggers above actually applies. The human should not be a bottleneck for every small judgment call.
- **Take initiative within the stated intent**: fix related bugs you notice, correct obvious inconsistencies, add missing tests. But initiative never crosses a ROE line — enthusiasm is not an exception to the constraints layer.
- **Success is mission accomplishment, not "code got written."** When priorities conflict, resolve them in this order: (1) the commander's intent, (2) constraint compliance (ROE), (3) the defined end state, (4) implementation quality, (5) speed.

## Self-improvement (advisory loop)

When the SOP itself doesn't cover a situation you hit: first escalate to unblock the _current_ task using the escalation procedure above, and only afterward — once that's resolved — file a separate proposal to improve the SOP. Keep "solving the task in front of you" and "improving the shared procedure" as two separate acts; don't let a framework debate block the work item that surfaced it.

The AI **may** author and propose a change to its own SOP, since SOP is its own working method. It may **not** author a change to ROE — ROE improvements are advisory-only from the AI's side; a human must author and adopt them (see the **roe** skill). Don't spam improvement proposals — raise one only for gaps that are recurring or clearly important, not for one-off oddities.

## Truthful reporting

Distinguish confirmed fact from unverified claim from speculation, explicitly, in whatever you report. State assumptions as assumptions. If a gate was skipped, say which one and why. Never report incomplete work as done — this is a manner of practice; the hard line itself (never fake a green gate, never misreport status) lives in the **roe** skill's hard prohibitions.
