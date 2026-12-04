# ADR-0250: The installer writes skills by default and command files on request

- **Status**: Accepted. The cleanup's ownership test rests on provisional decision P-4 of the 2026-12-03 release-2-2-0 task and awaits the maintainer's confirmation; see `## Notes`.
- **Date**: 2026-12-03
- **Supersedes**: in part, [ADR-0228](./0228-skills-install-where-each-tool-reads-them.md), its wizard label for the everyday option, which promised command files a default run no longer writes, and the sentence of its Neutral consequences that says the installer writes command files to `~/.claude/commands`. The skill roots, `--cursor-skills`, the `~/.cursor/skills` cleanup and `--print-skill-overrides` stand.
- **Tags**: installer, agent-skills, claude-code, codex, cursor, grok-build, clean-orphans, runtime-payload, agents-skills, adr-0160, adr-0210, adr-0228

## Context

Until 2.2.0, a sync with no flags wrote three command targets besides the skills:
`~/.claude/commands`, `~/.codex/prompts` and `~/.cursor/commands`. Each one duplicates a surface the
same tool already reads from the skills:

- Claude Code read 89 command files in `~/.claude/commands` beside 98 skills of the same names in
  `~/.claude/skills`. Its skills documentation (read 2026-12-03) says a skill wins over a command of
  the same name, which answers the question ADR-0228 left open in its Neutral consequences: the
  command copy is never the one that runs. It was not measured with `/context` on this machine.
- Codex custom prompts in `~/.codex/prompts` are deprecated in favor of skills, by Codex's own
  documentation and by the installer's own help text, and Codex reads the skills from
  `~/.agents/skills`.
- Cursor, renamed Grok Build on 2026-11-30 with its `.cursor` paths unchanged, still reads
  `~/.cursor/commands` and does not call it deprecated, but its old commands page now redirects to
  the migration to skills, and a default install could show each name up to three times (a command
  and two skill roots). The maintainer no longer has the app, so this was not tested locally.

Two smaller gaps sat next to these. The runtime payload (the spec and `wos/`, ADR-0129) was written
per selected tool, so a client that reads only `~/.agents/skills` (GitHub Copilot, Antigravity, Kiro,
Junie) found the skills and no payload unless another tool's payload happened to be installed beside
them; every skill points at the spec rather than carrying it (ADR-0210). And `--clean-orphans`
removed any `*.md` in the three command targets whose name was absent from `commands/`, with no
ownership check, so it could delete a user's own command file.

## Decision

A sync with no flags writes the skills and the runtime payload, and no command file. The three
command targets are written only on request, and the cleanup that removes command files checks that
each one is Fhorja's.

- `--claude-commands` writes `~/.claude/commands`, `--codex-prompts` writes `~/.codex/prompts`, and
  `--cursor-commands` writes `~/.cursor/commands`. Each applies only while its tool is selected (the
  `--*-only` flags still choose tools), `--project` follows the same flags for
  `PATH/.claude/commands` and `PATH/.cursor/commands`, and `--claude-dir`, `--codex-dir` and
  `--cursor-dir` still move each target. Every `--cursor-*` flag accepted before stays accepted.
- The runtime payload follows the tool selection, never the command flags, so a skills-only run
  still writes a payload root for every selected tool. When a run writes the shared skills root
  `~/.agents/skills`, it also writes the payload to `~/.agents/workflow-docs`, beside that root
  (`AGENTS_WORKFLOW_DOCS_DIR` moves it). The spec-resolution bullet every command carries names
  this root.
- The default skill set does not change: every skill, unfiltered, as ADR-0160 decided. `--profile`
  still filters both skills and command files when passed.
- A command file counts as Fhorja's only when its frontmatter `name:` equals its basename and it
  carries an `x-wos-profiles:` line (provisional P-4). `--clean-orphans` applies that test when it
  lists and again right before each deletion. It removes a Fhorja file whose command no longer
  exists from any of the three targets, and every Fhorja file from a target this run no longer
  writes while its tool is selected. It asks on a terminal, needs `--yes` otherwise, and deletes
  nothing under `--dry-run`. A file that fails the test is never listed and never removed.
- `scripts/tests/test-install-destinations.sh` pins the no-flag targets, each opt-in flag, the
  cleanup against Fhorja's and the user's files in all three targets, and the `--cursor-*` flags.
  `scripts/tests/test-install-payload.sh` pins the skills-only payload and the neutral root.

## Consequences

### Positive

- Claude Code lists each Fhorja name once on a default install, Codex no longer gets a deprecated
  surface it does not need, and Cursor no longer gets a third copy of each name.
- A client that reads only `~/.agents/skills` finds the spec and `wos/` at a fixed, named root.
- `--clean-orphans` can no longer delete a user's command file, including one named like a Fhorja
  command, which it could before in all three targets.

### Negative

- Anyone who relied on the command files from a default sync must now pass the flag for each
  target. `docs/MIGRATION.md` names the three flags, and the installer prints one line per target it
  skipped.
- Existing installs keep their command files, and the duplicate listing with them, until the
  operator runs `--clean-orphans`. The installer does not remove anything on its own.
- The `~/.cursor/commands` change was not tested on a machine with Cursor or Grok Build.
- The ownership test is a heuristic: a user's file that carries an `x-wos-profiles:` line and a
  `name:` equal to its basename counts as Fhorja's. No such file is known; the provisional decision
  says so.

### Neutral

- `--with-docs` is unchanged: it still writes the optional reading material to the Cursor and
  Claude payload roots only.
- A project install does not get a neutral payload root; the canonical repository or a tool's own
  payload root covers it.

## Alternatives considered

### Keep the command targets on by default and add opt-out flags

- No change for existing installs.
- Rejected: the duplicate is the default, the Codex surface is deprecated, and the skill wins over
  the command in Claude Code, so the default would keep writing copies nobody reads.

### Remove the command targets entirely

- Less code and no flags to document.
- Rejected: some operators still invoke `/prompts:<name>` or a Cursor slash command, and the cost of
  an opt-in flag is small.

### Clean up by name alone, as the legacy Codex skill cleanup does

- Simpler and consistent with `cleanup_legacy_codex_skills`.
- Rejected: the three command targets are shared with the user's own commands, and a name match
  alone is what made the old orphan rule unsafe. The frontmatter test matches what ADR-0228 already
  requires of a skill in `~/.cursor/skills`.

### Write the neutral payload only under a flag

- No new directory on machines that do not need it.
- Rejected: the clients that need it are exactly the ones whose users would not know to pass it.

## References

- `scripts/sync-workflow-slash-commands.sh` (the flags, `is_fhorja_command`, `clean_orphans`, the
  neutral payload root, the usage text).
- `commands/_shared/mandatory-context-bootstrap.md` (the spec-resolution bullet).
- `scripts/tests/test-install-destinations.sh` and `scripts/tests/test-install-payload.sh`.
- `docs/MIGRATION.md` (the 2026-12-03 upgrade section).
- Claude Code skills documentation, https://code.claude.com/docs/en/skills (read 2026-12-03).
- Codex custom prompts documentation, https://developers.openai.com/codex/custom-prompts.
- Grok Build announcement, https://grok.com/news/cursor-is-now-grok-build.

## Notes

- Provisional decision this rests on, from the 2026-12-03 release-2-2-0 task: P-4 (a command file is
  Fhorja's only when its frontmatter `name:` equals its basename and it carries an `x-wos-profiles:`
  line, checked at listing and at deletion; the existing orphan rule switches to it, and the cleanup
  covers the three targets that became opt-in). Impact: high. It replaced that task's P-2, whose
  evidence misdescribed the old orphan rule. The maintainer confirms or replaces it on the pull
  request.
- Locked decisions of the same task behind the rest: D-7 (`~/.cursor/commands` becomes opt-in with
  the other two, untested locally) and D-9 (every in-release item of the decided plan ships).
