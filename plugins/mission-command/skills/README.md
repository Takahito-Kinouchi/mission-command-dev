# Mission-Command Development skills

Mission-Command Development adapts military mission-type command (Auftragstaktik) to AI-driven software development: instead of dumping an entire task on an AI with no guidance, or micromanaging every step, a human gives **intent** and **constraints** and delegates the **means**. The human retains exactly three things — the intent, the constraints, and the final decision on the result — and everything in between is completed by the AI, including the AI delegating further to its own subagents.

This suite packages that doctrine as a Claude Code plugin (`mission-command`) with six skills:

- **mission-command** — the root doctrine and map. What Mission-Command Development is, the three points a human retains, the reversibility x coupling switch for when to fall back to directive control, and a planning checklist. Start here.
- **roe** (Rules of Engagement) — the human-held constraints layer: minimal, sharp, mechanically-enforced-where-possible prohibitions, and the category of irreversible/tightly-coupled operations that force escalation to a human.
- **sop** (Standard Operating Procedure) — the AI's own delegated working method: the default path from picking up a work item to a human-ratified result, the quality-gate matrix, and escalation triggers.
- **subagent-driven-development** — execution mechanics: why and how an orchestrating AI should delegate implementation, sequencing, and verification to subagents, and how to route tasks to models by capability need.
- **mc-init** — onboarding guide invoked as `/mission-command:init`; walks a fresh template checkout through filling in placeholders (`{{OWNER}}`/`{{REPO}}` etc.) up through the first push.
- **code-simplifier** — post-implementation simplification pass for clarity, consistency, and maintainability without changing behavior. Vendored from [getsentry/skills](https://github.com/getsentry/skills) (Apache-2.0); see [`code-simplifier/ATTRIBUTION.md`](./code-simplifier/ATTRIBUTION.md).

They relate as layers: **mission-command** is the doctrine and index; **roe** is what the AI must never do; **sop** is what the AI does by default; **subagent-driven-development** is how the AI actually carries SOP out. **mc-init** and **code-simplifier** are supporting tools that plug into that flow rather than part of the core doctrine stack.

## How to use / install

The skills are packaged as the `mission-command` Claude Code plugin (see
[`plugins/mission-command/.claude-plugin/plugin.json`](../.claude-plugin/plugin.json)), distributed via
this repository's own marketplace manifest
([`.claude-plugin/marketplace.json`](../../../.claude-plugin/marketplace.json)). Plugin-based
consumption is the supported path:

- In a project's `.claude/settings.json`, add this repository as an `extraKnownMarketplaces` entry
  and enable `mission-command@mission-command` in `enabledPlugins`. See
  [`docs/ops/plugin-consumption.md`](../../../docs/ops/plugin-consumption.md) for the exact snippet
  and both the template-user and add-to-existing-project paths.
- Claude Code then auto-discovers all skills under this `skills/` directory — no manual copying
  into a project's `.claude/skills/` is needed.

Skills can be adopted individually via `skillOverrides` once the plugin is enabled, but **roe** and
**sop** are meant to be read together with **mission-command** — the constraints layer and the
default procedure only make sense against the three-points model that motivates them.
