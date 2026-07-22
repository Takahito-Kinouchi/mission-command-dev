---
name: subagent-driven-development
description: Explains how an AI orchestrator should delegate implementation, sequencing, and verification to subagents rather than doing the work directly, including how to route tasks to models by capability need. Use when implementing a work item, when deciding whether to spawn a subagent, when an orchestrating agent is about to write code or run commands itself, or when someone asks "should I use a subagent for this", "how do I split work across agents", or "which model should handle this step".
---

# Subagent-Driven Development

## Orchestrate, don't implement

The main agent's job is to plan, dispatch subagents, and integrate their results — not to implement directly. When a work item is picked up, the default move is to hand its substance (implementation, sequencing, verification) to one or more subagents rather than writing the code or running the exploration inline in the orchestrating context.

This is the execution mechanic that fills the delegated region between the human's intent and the human's ratification described in the **mission-command** skill, and it's the default behavior described procedurally in the **sop** skill's step on delegating implementation.

**Why this matters, concretely:**

- **Isolation** — parallel work items run in separate contexts and don't collide with each other or with the orchestrator's own state.
- **Parallelism / throughput** — independent subtasks can run concurrently instead of serially through one context.
- **Cost control** — routing mechanical work to cheaper models (below) keeps token spend proportional to task difficulty.
- **Protecting the orchestrator's context window** — the orchestrator's context is a limited, valuable resource; filling it with exploration output or verbose command logs degrades every decision made afterward. Subagents absorb that noise and hand back only the distilled result.

## Model tiering for token economy

Route each task by what it actually demands, not by habit:

- **Implementation, reasoning, design judgment, and verification-judgment** ("does this actually work / is this actually correct") → a **capable model** (e.g. Claude Sonnet, or Claude Opus for the hardest reasoning).
- **Mechanical command execution, reporting, search, and exploration** (running a known command, listing files, fetching a known value, summarizing output) → a **fast, cheap model** (e.g. Claude Haiku).

When you're not sure which bucket a task falls into, default to treating it as reasoning and use the capable model. Misclassifying a reasoning task as mechanical produces silently wrong work; misclassifying a mechanical task as reasoning just costs a bit more — the failure modes aren't symmetric, so bias toward the safer, more expensive side when genuinely unsure.

## Standing authorization

In a project that has adopted this methodology, being asked to start a work item **is itself** the explicit delegation request. The orchestrator should default to spawning subagents to do the work, rather than waiting for a separate per-task instruction like "please use a subagent for this."

This deliberately overrides a more conservative harness default of not spawning subagents unless a task explicitly asks for one — in a mission-command project, accepting the work item already carries that authorization.

## The one exception

The only time to _not_ delegate to a subagent is the irreversible-and-tightly-coupled case defined in the **roe** skill. When work reaches an operation in that category, the orchestrator reverts to directive control and escalates to a human directly — it does not hand that specific step to a subagent to execute on its behalf. See the **roe** skill for the category, and the **mission-command** skill for the reversibility x coupling judgment behind it.

## Dispatch pattern

When handing a task to a subagent:

- **Brief it like a capable colleague who just arrived**, not like a script. State the goal, the relevant context the orchestrator already has (so the subagent doesn't have to rediscover it), and what "done" looks like for that specific subtask.
- **Give it the smallest scope that's still coherent.** A subagent that owns "implement this function and its tests" is easier to verify than one that owns "fix the feature," because its success criteria are concrete.
- **Prefer parallel dispatch for independent subtasks** and serial dispatch only when one subtask's output is genuinely required as another's input. Don't serialize work out of habit — that reintroduces the bottleneck this pattern exists to avoid.
- **Isolate subagents working on the same codebase concurrently** (e.g. separate working copies or worktrees) so their edits don't collide, mirroring the isolation step in the **sop** skill.

## Integrating results

The orchestrator is responsible for checking a subagent's work before treating it as done, not just relaying it upward:

- Verify that what the subagent reports matches what it actually changed — a subagent's summary describes its intent, not a guarantee of correctness.
- Reconcile conflicting outputs from parallel subagents before proceeding; don't let the human or the next stage discover the conflict.
- Carry forward only the distilled result into the orchestrator's own context — not the subagent's full transcript — to keep the context-window benefit described above.
