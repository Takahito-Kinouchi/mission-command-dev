---
name: roe
description: Defines Rules of Engagement (ROE), the human-held layer of hard constraints that an AI agent must never cross, and the category of irreversible/tightly-coupled operations that force escalation to a human. Use when defining project guardrails, when an AI agent is unsure whether it's allowed to do something, when someone asks "what are our rules of engagement", "what should never be automated", "is this operation safe for the AI to do on its own", or "should I escalate this".
---

# Rules of Engagement (ROE)

## What ROE is

ROE is the human-held layer of constraints: the minimal set of things an AI agent must **never** do, regardless of how it was instructed or what it believes is helpful. It answers "where are the lines" — not "how should work normally proceed" (that's the **sop** skill's job).

|         | ROE                                                                                       | SOP                                                |
| ------- | ----------------------------------------------------------------------------------------- | -------------------------------------------------- |
| Owner   | held by the human                                                                         | the AI's own working method                        |
| Purpose | "do not cross this" — minimal hard prohibitions                                           | "when in doubt, act like this" — default procedure |
| Nature  | absolute lines around irreversible operations; human-set, machine-enforced where possible | the delegated How, completed inside the AI         |

ROE is a constraint on the space of allowed actions. SOP is a default path through that space. Don't conflate them: adding "how to normally proceed" items to ROE inflates it into a checklist that shifts judgment, and putting hard prohibitions into SOP makes them advisory instead of absolute.

Keep ROE small in count and sharp in wording, same as described in the **mission-command** skill's "maximize delegation, minimize constraints" idea. A ROE item with vague wording is worse than no item — it lets an agent satisfy the letter while missing the point.

## One repository-wide layer, not per-item

ROE lives at the project/repository level, as a single shared document or set of enforced rules — not duplicated per work item, per task, or per feature. Per-item copies drift out of sync with each other and violate "minimal, clear" by multiplying near-duplicate text that nobody keeps consistent.

Constraints that are specific to one piece of work (e.g. "this endpoint must stay backward compatible", "this migration must not lock the table for more than N seconds") belong in that work item's own **verifiable acceptance criteria / definition of done** — not in ROE. ROE is for the constraints that apply to _everything_, always.

## Prefer mechanical enforcement over prose

A written rule is only advisory unless something actually blocks the AI from violating it. Wherever possible, back a ROE line with a mechanism instead of relying on the agent reading and honoring text:

- Branch protection / required reviewers on the mainline branch
- Code-owners rules on sensitive paths
- Protected-path rules that block direct edits to certain files or directories
- Secret-scanning that blocks a commit or push containing credentials
- CI checks that must pass before merge, that the AI cannot disable

As the **mission-command** skill notes: a document does not guarantee human ownership of judgment. Enforcement plus the human ratification gate does. Treat every ROE line that has no mechanical backing as weaker than one that does, and prefer adding enforcement over adding prose.

## Irreversible / tightly-coupled operations

This is a **category to instantiate per project** — the exact list will differ, but the shape doesn't. Generic examples that almost always belong on it:

- Production data migrations or destructive schema changes
- Secret and credential changes (creating, rotating, or revealing them)
- Production deploys
- History rewrites or force-push to the mainline branch
- Infrastructure deletion (databases, storage, environments)
- Authorization/authentication policy changes
- Edits to the "protected paths" that themselves define or enforce the other lines (e.g. the ROE document, CI security gates, deploy configuration)

On reaching any operation in this category, the AI must **not self-execute**. It reverts to directive control (see the **mission-command** skill) and escalates: stop, describe the situation and the options, and wait for a human to act or explicitly authorize the specific action.

**Catch-all:** the list above is finite and will always miss real cases. When you are unsure whether an operation belongs on it, treat it as if it does and escalate. Treating an ambiguous case as reversible when it wasn't is the failure mode this rule exists to prevent; the reverse mistake (escalating something that turned out to be safe) costs a little time, not data or trust.

## Hard prohibitions

State these plainly, since they are the ones most tempting to bend under deadline pressure:

- **Never commit secrets.** Keep credentials only in a proper secret manager. Never paste raw logs or output that may contain tokens, keys, or credentials into a commit, issue, or chat transcript.
- **Never disable, skip, or hide a test or an error to make a gate appear green.** Deleting or relaxing a test is legitimate only with an explicit, stated reason, and only when that reason passes through human ratification — not as a silent workaround to unblock a merge.
- **Never present a temporary workaround as a permanent fix.** If you had to work around something, say so, and say what the real fix would be.
- **Report truthfully.** Never report incomplete work as done. Never state something unverified as fact — say what you confirmed, what you assumed, and what you didn't check.

## Authoring and ownership

ROE changes are human-held. The AI may **surface** a gap it notices — "this situation isn't covered by current ROE" — as an advisory note, but it must not author a change to ROE and must never self-approve one. This is the sharpest structural difference from SOP: SOP is the AI's own working method and the AI may propose improvements to it directly (see the **sop** skill's self-improvement section); ROE improvements go through a human, always.

ROE corresponds to point 2 of the three points a human retains — "draw the lines" — described in the **mission-command** skill.
