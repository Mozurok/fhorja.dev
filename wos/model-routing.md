---
activation: model_decision
description: Two tables. The per-task one recommends a model SKU and Codex reasoning-effort keyed on the escalations a task records. The dispatch-role one (ADR-0236) maps the role a command names for each sub-agent it dispatches, mechanical or judgment, to a model and an effort per harness. Load when choosing which model to run a task with, when dispatching a sub-agent, or when the six-week SKU refresh comes due; command handoff lines stay vendor-neutral and never carry a SKU.
---

# wos/model-routing.md

Moved out of ADR-0025 on 2026-08-30 by ADR-0172; the ADR records the decision, this topic carries the operational table that has to be updated.

Each row maps a recorded escalation to a recommended Claude model. This is non-normative guidance (the user may override at runtime), but defaults reduce the "always use Opus" anti-pattern (Claude Max 20x users routinely waste plan capacity by running Opus for a single-file task with no escalation fired).

| What the task recorded | Default model | Codex reasoning-effort default | Rationale |
|---|---|---|---|
| `Escalations: none` | `claude-haiku-4-5` | `low` | Single-file, known decisions, under 5 files. Handles trivial-to-moderate edits without quality loss. Haiku 5.5 is the vendor's current Haiku; this row moves to it only after a measured comparison, together with the commands whose `suggested-model` names 4.5 (see the 2026-12-03 note below). |
| `impact-analysis` fired | `claude-sonnet-5-5` | `medium` | Multi-file, some research. The vendor describes it as the best combination of speed and intelligence, at $2/$10 per MTok against Opus 5.5's $4/$20. Sonnet 5.5 defaults to `high` effort on the API, so a `medium` row has to set it. Sweet spot for most coding work. |
| `decision-interview` fired | `claude-sonnet-5-5` (default) then `claude-opus-5-5` | `medium` then `high` | Multi-package or non-obvious tradeoffs. Start Sonnet; escalate to Opus when integration risk is high. |
| a strict surface | `claude-opus-5-5` | `high` | Auth, payments, compliance, multi-tenant. The vendor's stated model for long-running agentic coding and knowledge work, and its recommended starting point for most workloads. Worth the cost when blast radius is large. |
| long-horizon agentic work, or Opus 5.5 at higher effort still falling short | `claude-fable-5-2` | `high` | The vendor's own escalation path off Opus 5.5, in its words: for demanding reasoning and long-horizon agentic work. $8/$40 per MTok, slower. Not a default for anything; a deliberate step up. |

Model IDs and roles read from https://platform.claude.com/docs/en/about-claude/models/overview on 2026-12-03, HTTP 200 (first read from it on 2026-09-28). Roles are the vendor's own descriptions, not a benchmark claim of ours: this table has no independent measurement behind it and should not be read as one. Haiku 4.5 has left the vendor's latest-models table and kept its row. The other three SKUs this table carried until that date (Sonnet 4.6, Opus 4.7 and Opus 4.8) are still available as legacy models. Their exact IDs are deliberately NOT spelled here: a blind global sed over this tree on 2026-09-17 rewrote this very sentence, so it claimed the table had carried the NEW ids while calling them legacy in the same breath. A rename sweep rewrites the prose ABOUT the thing as readily as the thing, so the drift degraded the routing rather than breaking it, which is precisely why nothing surfaced it for 9.6 weeks.

Changed on 2026-09-22, five days after the previous scan and inside its cadence window: Claude Opus 5.5 (`claude-opus-5-5`) became the vendor's recommended starting point and Claude Opus 5 moved to its legacy list, still available. Two consequences for this table. The Opus rows now name 5.5, and 5.5 runs at `medium` effort by default on the API, where Opus 5 was not listed with a lower default, so a strict-surface task that wants `high` has to set it rather than inherit it. A six-week cadence could not have caught this: a model launch does not wait for the calendar.

Changed on 2026-09-28, six days after the previous scan: Sonnet 5.5 (`claude-sonnet-5-5`, $2/$10 per MTok, default effort `high`, "The best combination of speed and intelligence", retirement not sooner than September 28, 2027) became current and Sonnet 5 moved to the legacy list, still available. The two per-task rows that name Sonnet and the `mechanical` dispatch role now name 5.5. Opus 5.5 is unchanged and still the recommended starting point. The Claude Code alias `sonnet` resolved to `claude-sonnet-5-5` in a session transcript the same day, so a dispatch that passes `sonnet` already ran Sonnet 5.5.

Changed on 2026-12-03, the first scan since 2026-09-28. Haiku 5.5 (`claude-haiku-5-5`, released 2026-10-07, from $0.10/$0.50 per MTok for prompts up to 100,000 tokens and $0.50/$2.50 above, default effort `medium` on the API) became the current Haiku. It is the first Haiku that takes the effort parameter: thinking is adaptive only, and a request that sends manual extended thinking (`budget_tokens`) returns an error. Fable 5.2 (`claude-fable-5-2`, $8/$40 per MTok, default effort `high` on the API) replaced Fable 5.1 ($10/$50, still Active) in the long-horizon row. In Claude Code the `fable` alias resolves to Fable 5.2 from v2.1.321, except in Claude apps gateway sessions, but no Fable model is the default on any plan or provider: the default model is Opus 5.5, and Sonnet 5.5 on Foundry. On Pro, Max, Ultra, Team and Enterprise plans, a `claude-fable-5-1` saved in user settings moves to the `fable` alias (Team and Enterprise wait for the organization's settings). Console accounts, third-party providers, and project, local or managed settings keep `claude-fable-5-1`.

Claude Code runs all four current models (Fable 5.2, Opus 5.5, Sonnet 5.5 and Haiku 5.5) at `medium` effort by default, whatever the API default is, so every row above that wants another level sets it. The aliases differ by provider. `opus` resolves to Opus 5.5 everywhere, but `sonnet` and `haiku` resolve to Sonnet 5.5 and Haiku 5.5 only on the Anthropic API: on Bedrock they resolve to Sonnet 4.5 and Haiku 4.5, and the other providers fall in between. A row that names an alias runs an older model on those providers unless the provider's model variable is pinned.

Dated and worth watching: `claude-haiku-4-5` is still Active on the vendor's deprecations page, with a retirement "not sooner than October 15, 2026". That date passed seven weeks before this scan and no deprecation notice has been posted. The vendor gives at least 60 days' notice before it retires a public model, so the row keeps working until a notice appears there.

Codex column note (v3 wave1, item I): the effort defaults are a PROPOSED mapping, not validated. The only cross-model dogfood to date (bv3, 2026-07-20/21) ran a single effort setting for the whole session, undifferentiated by tier. The Override rules below apply to the effort column textually (escalating up is always valid; do not demote below the row's default; per-task, recorded in TASK_STATE.md).

### Override rules

- Picking a stronger model than the row suggests is always valid. When in doubt, pick stronger. There is no ladder of named tiers to walk up: ADR-0207 retired the labels and kept the escalations, and a strict surface is a categorical trip condition rather than the top rung.
- Dropping from Opus to Sonnet on a strict surface is NOT recommended. If the routing feels wrong, fix the recorded escalations at task-init, which emits the fired disqualifier rather than a label; do not demote the model.
- Override is per-task, not per-session. The chosen model is recorded in `TASK_STATE.md` beside the `Escalations:` line so it survives session breaks.
- The row is advice for the session a person starts, not a step in a running chain. An attended chain on another model does not stop to hand itself over or suggest a new session: it continues on the session's model and reaches a cheaper or stronger one through the dispatch roles below (ADR-0241).

### Verification cadence

Last scanned: 2026-12-03
Cadence: 6 weeks

Sources reopened on 2026-12-03, all HTTP 200:
- https://platform.claude.com/docs/en/about-claude/models/overview
- https://platform.claude.com/docs/en/models/haiku-5-5/overview
- https://platform.claude.com/docs/en/models/haiku-5-5/whats-new-haiku-5-5
- https://platform.claude.com/docs/en/about-claude/model-deprecations
- https://code.claude.com/docs/en/model-config
- https://code.claude.com/docs/en/sub-agents
- https://code.claude.com/docs/en/changelog (entries 2.1.217, 2.1.292, 2.1.316, 2.1.317)
- https://learn.chatgpt.com/docs/agent-configuration/subagents

Every 6 weeks, open the vendor's model overview, update the SKUs and roles in this table, and move the
`Last scanned:` line above. Coding-model SOTA moves fast. Stale SKUs degrade the routing more than no
routing at all, and that sentence was already in this file on 2026-07-11 while the table sat 9.6 weeks
past its own cadence with nothing measuring it. The two lines above are machine-readable for exactly
that reason; `scripts/check-doc-currency.sh` reads them and reports the age in lint.

### Why hardcode SKUs here

The "no model SKUs in handoff lines" rule in `WORKFLOW_OPERATING_SYSTEM.md` → `## Global output contract` → `### Work complexity (capability routing)` exists for *runtime handoff lines* read by external tools (Cursor, others) that need vendor-neutral routing. This topic is the project-level configuration where SKU choice belongs (it moved out of ADR-0025 under ADR-0172); updating one file is cheaper than updating handoff lines across every command when SOTA shifts. The same reason puts the dispatch-role table here rather than a model name at each dispatch site (ADR-0236).

### Tracking

`scripts/track-model-usage.sh` parses Claude Code session transcripts and writes a per-session CSV (model used, message count, tool-use count, timestamps, project folder) to a maintainer-local, gitignored path. It is a usage baseline, not a routing audit: it records no escalations and no per-task record, so whether a task followed this table's recommendation and what cost delta that produced is not measured yet.

## Dispatch roles

Added by ADR-0236. The table above picks the model for the session that runs a task. This one picks the model and effort for each sub-agent a command dispatches. A command names the role of every sub-agent it dispatches and never a model or an effort; the dispatching session looks the role up here. This is the one place the mapping lives, so when the lineup moves, this table changes and no command does.

| Role | What it covers | Claude Code model | Claude Code effort | Codex effort (`model_reasoning_effort`) |
|---|---|---|---|---|
| `mechanical` | Reading and returning what was found without a verdict, extraction, generation from an approved input, execution of an approved slice | `claude-sonnet-5-5` (alias `sonnet`) | `medium` | `medium` |
| `judgment` | The plan, the `approve-plan` review, every review and verification verdict, cross-item synthesis | `claude-opus-5-5` (alias `opus`) | `high` | `high` |

How each harness applies a role:

- Claude Code, Workflow `agent()` call: pass the row's `model` and `effort` per call.
- Claude Code, `Agent` tool: pass the row's `model` and `effort` on every call. The `model` parameter takes the alias (`sonnet`, `opus`), not a full model ID. The per-call `effort` parameter needs Claude Code v2.1.292 or later, and it has to be passed: since v2.1.317 a sub-agent on a model other than the session's runs at that model's saved effort or its default (`medium` for Opus 5.5 in Claude Code), not at the session's. Where a dispatch cannot pass `effort`, setting `CLAUDE_CODE_SUBAGENT_EFFORT` to the row's effort is the alternative; it applies when no definition, parent or turn names a level. On a version before v2.1.292 with neither, the dispatch falls back to the session effort, so a session that dispatches `judgment` work runs at the judgment effort or above. `CLAUDE_CODE_EFFORT_LEVEL`, when set, overrides all of these. The dispatching command writes the effort the sub-agent ran at and where it came from in its transcript, as `effort: high (passed per call)`, `effort: high (CLAUDE_CODE_SUBAGENT_EFFORT)` or `effort: high (session)`, so a reader can see it.
- Codex: set the row's effort through the agent's `model_reasoning_effort`, in the agent file or as `agents.default_subagent_reasoning_effort`. Leave the model unset so the agent inherits the session's: the Claude model column does not apply to it.
- Cursor and any harness with no per-agent model or effort field: inherit both, and name the role in the dispatch prompt. The role changes cost, never correctness, so this degradation loses nothing a command depends on.

Rules:

- Never route judgment down. A `judgment` dispatch never takes the mechanical row; when the harness cannot apply the judgment row it inherits the session model, never a weaker one.
- When a dispatch could be either, it is `judgment`.
- Overriding up is always valid. Overriding a `mechanical` dispatch to the judgment row needs no reason.
- A fleet's own `suggested-model` stays at or above the model its workers' role resolves to (`wos/sub-agent-orchestration.md ## Role-aware dispatch protocol`).
- The rows are provisional (P-1 of the 2026-09-28 model-effort-by-role task). Experiment E1 of the parallel-work research checks the mechanical row: if routed tasks do not use less strong-model output with no extra review findings, change the row here.
- No row names Haiku. E1's treatment arm is Sonnet at medium, and no run of this workflow has measured Haiku 5.5 in either role. A third role is added when a measurement asks for one.
