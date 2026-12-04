# Agent directive template

Paste this into the always-loaded instruction file of the repository you work in, once per
repository:

- `AGENTS.md` for Codex, for Claude Code 2.1.277 or later, and for agents that read it. Claude Code
  reads `AGENTS.md` only when the repository has no `CLAUDE.md`, `.claude/CLAUDE.md` or
  `CLAUDE.local.md`. If it has one, add a line `@AGENTS.md` to that file, or paste the paragraph
  there instead.
- `.cursor/rules/fhorja.mdc` with `alwaysApply: true` in its frontmatter for Cursor. Cursor was
  renamed Grok Build on 2026-11-30; its rules still live in `.cursor/rules` (checked 2026-12-03).
- Zed reads only the first file it finds at the root from a fixed list, and `.rules`, `.cursorrules`
  and `.github/copilot-instructions.md` are among those ahead of `AGENTS.md`. If one of those
  exists, paste the paragraph into it.

Installing Fhorja gives an agent the commands. This gives it the instruction to use them. Measured
2026-09-01: with the skills installed and nothing else, an agent handed a one-file task does the
task and never opens one. With the paragraph below in the always-loaded file, the same model on the
same brief ran `task-init`, `implementation-plan` and `implement-approved-slice` and halted at the
commit-evidence floor. See `docs/adr/0189-the-directive-is-the-missing-install-step.md`. That floor
still refuses on its own terms; on an attended git repository with a configured remote, what comes
after it is different now: `branch-commit --apply` and `pr-package --apply` run on without a human
stop, all the way to a pushed task branch and a draft PR (ADR-0233).

---

**Start engineering work by running `task-init`.** Scope: any change to a file in this repository,
however small, so a typo fix is a task. Do not edit a file before the task folder
exists. A turn that changes no file, such as a question or a read-only review, is not a task.
Reason: the task folder keeps the plan, the decisions and the evidence, and small work gets a short
pipeline rather than none; without this rule an agent makes a small change and opens no task
(ADR-0189). Then follow the `Run now:` line of each command's Handoff without waiting to be asked.

When a task is already active, read its `TASK_STATE.md` first and continue from
`## Recommended next step` rather than starting a new one.

---

## Adjusting it

The 2026-09-01 measurement used an earlier wording with the same three parts. The 2026-12-03 wording
adds the rule's scope and its reason (ADR-0251) and has not been measured again. Change it if your
repository needs different words, and keep the three things it does:

1. It names the entry command, so there is nothing to infer.
2. It says a small change is still a task, which is the judgment that stops an agent from starting.
   In both runs without this line the agent produced a correct answer and no task, which reads as
   having decided the work was too small to deserve ceremony. Its scope keeps it off a turn that
   changes no file.
3. It says to follow the `Run now:` line without being asked, which is the ADR-0186 chaining
   contract, extended by ADR-0233 to the draft PR on a repository with a remote, stated where the
   agent will actually read it.

Removing any of the three has not been measured. Removing the second is the one most likely to
undo the effect.

## Opting in instead

Always-on is the default (ADR-0189, kept by ADR-0251). To run Fhorja only when you ask for it, leave
the paragraph out and call a command by name. Expect what the measurement showed: handed a small
change, the agent makes it and opens no task.

In Codex you can also keep a skill from being chosen on its own. Add `agents/openai.yaml` next to
the skill's `SKILL.md`:

```yaml
policy:
  allow_implicit_invocation: false
```

The default is `true`. With `false`, Codex runs the skill only when you call it as `$<name>`. Source:
https://learn.chatgpt.com/docs/build-skills, read 2026-12-03 (https://developers.openai.com/codex/skills
redirects there). The installer does not write this file, and a sync replaces each skill folder, so
add it again after a sync.
