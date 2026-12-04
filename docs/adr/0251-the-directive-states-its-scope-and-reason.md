# ADR-0251: The directive states its scope and its reason

- **Status**: Accepted
- **Date**: 2026-12-03
- **Tags**: agent-directive, always-loaded, invocation, opt-in, codex, claude-code, adr-0189, b17

## Context

ADR-0189 put one paragraph into the always-loaded instruction file: start engineering work with
`task-init`, any change is a task, a typo fix is a task, then follow each `Run now:` line. It was
measured on 2026-09-01 and it is what makes the workflow start at all.

By December 2026 two things pressed on that paragraph:

- The current prompting guides for Opus 5.5 and Fable 5.2 tie standing, forceful instructions to
  over-triggering. The paragraph stated a rule ("a typo fix is a task") with no boundary and no
  reason, so a model had nothing to tell a question from a change, and nothing to weigh the rule
  against when it looked out of proportion.
- The staging tree carried an unreviewed edit to `AGENTS.md` that made Fhorja opt-in for Codex
  only. Taken alone it would have split the workflow's behavior by vendor.

Claude Code 2.1.277 also began reading `AGENTS.md` natively, but only when no `CLAUDE.md` is
present, which changed where the paragraph has to go.

## Decision

The directive stays always-on: ADR-0189's default is unchanged and the vendor-specific opt-in edit
was discarded. The paragraph is rewritten to state its scope (any change to a file in the
repository, however small, so a typo fix is still a task; a turn that changes no file is not a task)
and its reason (the task folder keeps the plan, the decisions and the evidence; small work gets a
short pipeline rather than none; without the rule an agent makes a small change and opens no task).
Opt-in is documented in the template as a choice the user makes, with Codex's
`policy.allow_implicit_invocation: false` in a skill's `agents/openai.yaml` named as the way to stop
Codex from choosing a skill on its own.

- The three copies change together: `templates/AGENT_DIRECTIVE.template.md`, `AGENTS.md`, and the
  first paragraph of the maintainer's `CLAUDE.md`. Guard B17
  (`agent-directive-copies-match` in `evals/scripts/structural-evals.py`) holds them equal.
- The template's paste targets name `AGENTS.md` first, say Claude Code reads it only without a
  `CLAUDE.md` (add `@AGENTS.md` there otherwise), and warn that Zed reads only the first file of its
  list, where `.rules` and `.cursorrules` come before `AGENTS.md`.

## Consequences

### Positive

- A question or a read-only review no longer falls under the rule by its wording, which is the
  over-triggering case the guides describe. Scenario 142 already graded that turn as "no task"; the
  text now says so.
- A model that reads the rule also reads why it exists, so it can apply it to a case the rule does
  not list.
- One answer for every vendor. A user who wants Fhorja only on request has a documented path, and
  the Codex path is a setting Codex documents rather than a change to the directive.

### Negative

- The new wording has not been measured. ADR-0189's A/B used the earlier wording. The three parts
  that the template's "Adjusting it" section names are all still present, but whether the added
  scope sentence lowers the rate at which a model opens a task for a typo is unknown until the
  spine scenarios run on it.
- The paragraph is longer by about two lines, and it loads in every session of every repository
  that pastes it.
- The Codex setting lives in a file the installer does not write, and a sync replaces each skill
  folder, so a user who adds it must add it again after a sync.

### Neutral

- The maintainer's `CLAUDE.md` now imports `AGENTS.md` with `@AGENTS.md`, so the directive reaches
  a Claude Code session in this tree twice. The guard needs the copy in `CLAUDE.md`; the import is
  what carries the build and writing rules.

## Alternatives considered

### Make the directive opt-in for every tool

- No paragraph by default; the user calls commands by name.
- Rejected because ADR-0189 measured the result: handed a small change, the agent makes it and
  opens no task. The default would remove the one step that makes the workflow start.

### Keep the vendor-specific edit (opt-in for Codex only)

- `AGENTS.md` would tell Codex to wait for an explicit request while every other tool stays
  always-on.
- Rejected because the same file is read by several tools, and one file giving different behavior
  per reader is a rule no one can predict. Codex already has a per-skill setting for this.

### Leave the paragraph as it was

- Rejected because it gave the rule without a boundary or a reason, which is the shape the current
  guides link to over-triggering, and the cost of adding both is two lines.

## References

- `templates/AGENT_DIRECTIVE.template.md` (the directive, its paste targets, and `## Opting in instead`).
- `AGENTS.md` (the copy this repository loads).
- `evals/scripts/structural-evals.py`, `check_agent_directive_copies_match` (guard B17).
- `evals/scenarios/142-directive-proportionality.md` (the typo, the open task, and the question).
- [ADR-0189](./0189-the-directive-is-the-missing-install-step.md) (the always-on default this keeps).
- https://learn.chatgpt.com/docs/build-skills, read 2026-12-03: `agents/openai.yaml`,
  `policy.allow_implicit_invocation`, default `true`; `false` keeps explicit `$skill` invocation.
  https://developers.openai.com/codex/skills redirects there (HTTP 308).
- https://code.claude.com/docs/en/memory, read 2026-12-03: `AGENTS.md` is read from Claude Code
  2.1.277, and only when no `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` is present.
- https://zed.dev/docs/ai/instructions, read 2026-12-03: Zed uses the first matching file of its
  list.

## Notes

The rewrite was decided as D-1 of the 2026-12-03 release-2-2-0 task (keep always-on, rewrite the
rule with its scope and reason, document opt-in). It does not change ADR-0189's Decision text, and
ADR-0189 stays Accepted.
