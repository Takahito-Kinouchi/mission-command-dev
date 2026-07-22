---
name: mission-command
description: Explains Mission-Command Development, a delegation doctrine for AI-driven software work adapted from military mission-type command, and maps to the rest of the suite. Use when starting an AI-driven development effort, when deciding how much to delegate to an AI agent, when a human is unsure what to specify versus leave to the AI, or when someone asks "how should I delegate this to the AI", "what's mission-command development", "how much should I let the agent decide", or "am I micromanaging this agent".
---

# Mission-Command Development

## What this is

Mission-Command Development adapts military mission-type command (Auftragstaktik) to AI-driven software development. It answers a practical question: how much should a human specify when delegating work to an AI agent?

There are two failure modes:

- **Dumping everything on the AI** ("build me an app") with no stated intent or constraints. The AI has nothing to anchor decisions to, so it drifts — architecture wanders, priorities are guessed, and nobody can tell if the result is actually what was wanted.
- **Micromanaging every step** (specifying each file, each command, each line). The human becomes the bottleneck, the AI's judgment goes unused, and the throughput advantage of delegating disappears.

Militaries solved an analogous problem long ago: give a subordinate **intent and constraints**, and delegate the **means**. That is mission-type command. This suite applies the same shape to AI delegation.

## Maximize delegation, minimize constraints

Hand off the entire **How** — implementation, sequencing, verification — to the AI. Do not order the steps; order the outcome.

Constraints should be **few in quantity and sharp in quality**. These are independent axes, and you need both:

- **Few**: every extra constraint is a place the human has to keep re-litigating, and it crowds out the AI's own judgment.
- **Sharp**: an ambiguous constraint is worse than none, because the AI can satisfy its letter while drifting through its spirit — it "stays in bounds" while missing the point. A vague rule invites rationalization; a sharp one doesn't.

## The three points the human retains

Between these three points, everything is completed inside the AI — planning, implementation, verification, and the AI delegating further to its own subagents.

1. **Issue the intent** (What/Why) — the value judgment of what counts as good. Military analog: Commander's Intent.
2. **Draw the lines** (constraints that must not be crossed). Military analog: Rules of Engagement. See the **roe** skill.
3. **Own the result** (accept or reject it, and carry accountability for that choice). Authority can be delegated; responsibility cannot.

Everything between issuing intent and owning the result is the delegated region — see the **sop** skill for the default procedure that fills it, and the **subagent-driven-development** skill for how the AI actually executes there.

## The reversibility x coupling switch

Mission-type delegation is not strictly superior to directive control (the human directly holding the procedure step by step). It is the better default only when a mistake is recoverable.

Judge every operation on two axes:

- **Reversibility** — can a mistake be undone?
- **Coupling** — how tightly does this action bind to everything else, i.e. how far does a mistake propagate?

**Reversible + loosely-coupled** → delegate freely, let the AI decide the How.
**Irreversible + tightly-coupled** (a "minefield" — one wrong step destroys something that can't be rebuilt) → stop delegating, revert to directive control, and escalate to a human before acting. See the **roe** skill for a concrete category of such operations.

## What can never be delegated

Two things are structurally non-delegable, not just currently hard:

- **Genuine value judgments** — choosing between options when the measurable indicators are tied. That choice comes from outside the measured axes, and an AI can only reproduce "what was previously considered good," not originate a new value judgment. When you hit a genuine tie, escalate rather than guess.
- **Accountability** — an AI cannot be an accountable subject. Authority over _how_ can be delegated; who _answers for_ the result cannot.

## The two guarantee devices

Human ownership of judgment is guaranteed by mechanisms, not by documentation — a document can be written by the AI too, so "it's written down" does not by itself prove a human decided anything. Two devices actually guarantee it:

1. **Mechanically-enforced constraints** the AI can neither author nor self-approve (see the **roe** skill).
2. **A ratification gate** — the final incorporation of any result (e.g. a merge) always passes through one human vote, held by the human alone.

Anything that isn't backed by one of these two devices is a convention, not a guarantee — treat it accordingly.

## Map of the suite

- **roe** — the constraints layer: what the human holds, what's mechanically enforced, and the catalog of irreversible/tightly-coupled operations that force escalation.
- **sop** — the delegated standard procedure: the default path the AI follows between intent and ratification, plus quality gates and escalation triggers.
- **subagent-driven-development** — execution mechanics: how the AI orchestrates subagents to do the actual work, and how to route tasks by model capability.

## Planning checklist

Before delegating a piece of work, check:

- Did I state the intent (What/Why), not just a task list?
- Did I define what "done" looks like?
- Did I draw the minimal set of sharp constraints — and avoid ordering the How?
- Have I judged reversibility x coupling for anything risky in scope, and flagged the irreversible/tightly-coupled parts for escalation instead of delegation?
- Is human ownership guaranteed by enforcement + a ratification gate — not just a written note?
- Will I escalate on a genuine tied value judgment instead of letting the AI guess?
- Did I put an advance-approval gate on low-reversibility or subjective areas (e.g. approve a shape or mockup before it's built)?
