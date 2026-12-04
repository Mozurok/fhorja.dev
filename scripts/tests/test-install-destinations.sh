#!/usr/bin/env bash
# test-install-destinations.sh -- pins where the installer writes skills, what it removes,
# and the checks it runs on itself (ADR-0228).
# Run from anywhere:  bash scripts/tests/test-install-destinations.sh
#
# What it asserts, each against a run of the real installer:
#   1. A default install writes the skills to ~/.claude/skills and ~/.agents/skills and
#      not to ~/.cursor/skills, and `--help` names exactly the roots the run wrote.
#   2. --cursor-skills writes ~/.cursor/skills as well.
#   3. --project follows the same default, and --cursor-skills restores its .cursor/skills.
#   4. --clean-orphans removes Fhorja skills from ~/.cursor/skills only after a confirmation,
#      never under --dry-run, and never a skill that is not Fhorja's, even one whose name
#      matches a Fhorja skill.
#   5. --print-skill-overrides prints a skillOverrides object and writes nothing.
#   6. The skills preflight: drift refuses before any write and names the fix command, a
#      machine without python3 gets a named line and the install continues, and --no-skills
#      skips the check.
#   7. The wizard's everyday option does not promise every skill.
#   8. The three command targets are opt-in (C3, ADR-0250): a no-flag install, and its dry
#      run, write nothing to ~/.claude/commands, ~/.codex/prompts or ~/.cursor/commands, and
#      --claude-commands, --codex-prompts and --cursor-commands each bring one target back.
#   9. --clean-orphans in those three targets (C1, C2, provisional P-4): it lists and removes
#      a file only when the file is Fhorja's (frontmatter name equals the basename and an
#      x-wos-profiles line), removes nothing without a confirmation or --yes and nothing under
#      --dry-run, and never removes a user's file, even one named like a Fhorja command.
#  10. Every --cursor-* flag the installer accepted before 2.2.0 still parses (R3).
#
# Every run sets HOME to a scratch directory and sets no other destination, so the defaults
# under test are the installer's own and the real home is never touched.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SYNC="$REPO_ROOT/scripts/sync-workflow-slash-commands.sh"

fails=0
checks=0
pass() { checks=$((checks+1)); echo "  ok   $1"; }
fail() { checks=$((checks+1)); echo "  FAIL $1"; fails=$((fails+1)); }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

SKILL_N="$(find "$REPO_ROOT/.claude/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"
CORE_N="$(grep -l 'x-wos-profiles: \[[^]]*core' "$REPO_ROOT"/commands/*.md "$REPO_ROOT"/commands/*/SKILL.md 2>/dev/null | wc -l | tr -d ' ')"
if [ "$SKILL_N" -lt 50 ] || [ "$CORE_N" -lt 10 ]; then
  echo "HARNESS ERROR: implausible skill counts ($SKILL_N skills, $CORE_N core) under $REPO_ROOT" >&2
  exit 2
fi

# run_in <home> <installer> [args...] -> exit code; output in $TMP/out.txt. stdin is
# /dev/null so a confirmation can never be answered by a terminal the test happens to run in.
run_in() {
  local home="$1" sync="$2"; shift 2
  mkdir -p "$home"
  HOME="$home" KIMI_CODE_HOME="$home/.kimi-code" bash "$sync" "$@" </dev/null >"$TMP/out.txt" 2>&1
  echo $?
}
skills_in() { find "$1" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' '; }

# 1. The default roots, and --help naming exactly those.
H="$TMP/h1"
rc=$(run_in "$H" "$SYNC")
c="$(skills_in "$H/.claude/skills")"; a="$(skills_in "$H/.agents/skills")"
if [ "$rc" != "0" ]; then
  fail "a default install exited $rc: $(tail -3 "$TMP/out.txt" | tr '\n' ' ' | cut -c1-160)"
elif [ "$c" != "$SKILL_N" ] || [ "$a" != "$SKILL_N" ]; then
  fail "a default install wrote $c skill(s) to ~/.claude/skills and $a to ~/.agents/skills, want $SKILL_N each"
elif [ -e "$H/.cursor/skills" ]; then
  fail "a default install wrote ~/.cursor/skills ($(skills_in "$H/.cursor/skills") skills); it is opt-in"
else
  pass "a default install writes $SKILL_N skills to ~/.claude/skills and ~/.agents/skills, none to ~/.cursor/skills"
fi
written="$(for d in "$H"/.*/skills; do [ -d "$d" ] && printf '~/%s\n' "${d#$H/}"; done | sort | tr '\n' ' ')"
named="$(bash "$SYNC" --help 2>&1 | sed -n 's/^Default skill roots: \(.*\)/\1/p' | grep -oE '~/\.[a-z-]+/skills' | sort | tr '\n' ' ')"
[ -n "$named" ] && [ "$named" = "$written" ] \
  && pass "--help names the default skill roots the run wrote ($named)" \
  || fail "--help names default skill roots '${named}', the default run wrote '${written}'"

# 2. --cursor-skills restores ~/.cursor/skills.
H="$TMP/h2"
rc=$(run_in "$H" "$SYNC" --cursor-skills)
[ "$rc" = "0" ] && [ "$(skills_in "$H/.cursor/skills")" = "$SKILL_N" ] && [ "$(skills_in "$H/.agents/skills")" = "$SKILL_N" ] \
  && pass "--cursor-skills writes ~/.cursor/skills as well as ~/.agents/skills" \
  || fail "--cursor-skills: exit $rc, ~/.cursor/skills holds $(skills_in "$H/.cursor/skills"), want $SKILL_N"

# 3. --project follows the same default.
H="$TMP/h3"; P="$TMP/proj3"; mkdir -p "$P"
rc=$(run_in "$H" "$SYNC" --project="$P")
if [ "$rc" != "0" ]; then
  fail "--project exited $rc"
elif [ -e "$P/.cursor/skills" ]; then
  fail "--project still writes PROJECT/.cursor/skills by default"
elif [ "$(skills_in "$P/.claude/skills")" != "$SKILL_N" ] || [ "$(skills_in "$P/.agents/skills")" != "$SKILL_N" ]; then
  fail "--project wrote $(skills_in "$P/.claude/skills") to .claude/skills and $(skills_in "$P/.agents/skills") to .agents/skills, want $SKILL_N each"
else
  pass "--project writes PROJECT/.claude/skills and PROJECT/.agents/skills, not PROJECT/.cursor/skills"
fi
P="$TMP/proj3b"; mkdir -p "$P"
rc=$(run_in "$TMP/h3b" "$SYNC" --project="$P" --cursor-skills)
[ "$rc" = "0" ] && [ "$(skills_in "$P/.cursor/skills")" = "$SKILL_N" ] \
  && pass "--project with --cursor-skills writes PROJECT/.cursor/skills" \
  || fail "--project --cursor-skills: exit $rc, PROJECT/.cursor/skills holds $(skills_in "$P/.cursor/skills")"

# 4. --clean-orphans and ~/.cursor/skills. Three skills planted: a real Fhorja skill copied
#    from the repo, a third-party skill with its own name, and a third-party skill that
#    borrows a Fhorja name but carries no x-wos-profiles key. Only the first may ever go.
H="$TMP/h4"; CS="$H/.cursor/skills"
plant() {
  rm -rf "$CS"; mkdir -p "$CS/other-vendor-skill" "$CS/review-hard"
  cp -R "$REPO_ROOT/.claude/skills/task-init" "$CS/task-init"
  printf -- '---\nname: other-vendor-skill\ndescription: not ours\n---\nbody\n' > "$CS/other-vendor-skill/SKILL.md"
  printf -- '---\nname: review-hard\ndescription: a user skill that shares a name\n---\nbody\n' > "$CS/review-hard/SKILL.md"
}
survivors() { ls "$CS" 2>/dev/null | sort | tr '\n' ' '; }
plant
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans)
s="$(survivors)"
[ "$rc" = "0" ] && [ "$s" = "other-vendor-skill review-hard task-init " ] && grep -q "$CS/task-init" "$TMP/out.txt" \
  && pass "--clean-orphans without a confirmation lists the Fhorja skill and removes nothing" \
  || fail "--clean-orphans without a confirmation: exit $rc, left '$s'"
plant
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans --yes --dry-run)
s="$(survivors)"
[ "$rc" = "0" ] && [ "$s" = "other-vendor-skill review-hard task-init " ] \
  && pass "--clean-orphans --yes under --dry-run removes nothing" \
  || fail "--clean-orphans --yes --dry-run left '$s' (exit $rc)"
plant
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans --yes)
s="$(survivors)"
[ "$rc" = "0" ] && [ "$s" = "other-vendor-skill review-hard " ] \
  && pass "--clean-orphans --yes removes the Fhorja skill and keeps both skills that are not Fhorja's" \
  || fail "--clean-orphans --yes left '$s' (exit $rc); want other-vendor-skill and review-hard only"
plant
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans --yes --cursor-skills)
s="$(survivors)"
[ "$rc" = "0" ] && [ "$s" = "other-vendor-skill review-hard task-init " ] \
  && pass "--clean-orphans leaves ~/.cursor/skills alone while --cursor-skills keeps it a destination" \
  || fail "--clean-orphans --cursor-skills left '$s' (exit $rc)"

# 5. --print-skill-overrides prints and writes nothing.
H="$TMP/h5"; mkdir -p "$H"
HOME="$H" bash "$SYNC" --print-skill-overrides=core </dev/null >"$TMP/ov.json" 2>"$TMP/ov.err"; rc=$?
n="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); v=d["skillOverrides"]; assert set(v.values())=={"name-only"}; print(len(v))' "$TMP/ov.json" 2>/dev/null)"
if [ "$rc" != "0" ]; then
  fail "--print-skill-overrides=core exited $rc"
elif [ "$n" != "$((SKILL_N - CORE_N))" ]; then
  fail "--print-skill-overrides=core printed ${n:-no valid object}, want $((SKILL_N - CORE_N)) name-only entries"
elif [ -n "$(find "$H" -mindepth 1 2>/dev/null | head -1)" ]; then
  fail "--print-skill-overrides wrote under HOME: $(find "$H" -mindepth 1 | head -2 | tr '\n' ' ')"
else
  pass "--print-skill-overrides=core prints $n name-only entries as JSON and writes nothing"
fi
HOME="$H" bash "$SYNC" --print-skill-overrides=full </dev/null >/dev/null 2>&1; rc=$?
[ "$rc" = "2" ] && pass "--print-skill-overrides refuses a tier other than minimal or core (exit 2)" \
  || fail "--print-skill-overrides=full exited $rc, want 2"

# 6. The skills preflight, run from a copy of the parts of the repository the installer and
#    build-agent-skills.sh read, so a drifted skill can be planted without touching the tree.
COPY="$TMP/repo"; mkdir -p "$COPY"
for part in commands .claude scripts wos templates WORKFLOW_OPERATING_SYSTEM.md README.md WORKFLOW_DEMO.md COMMAND_PROMPT_STUBS.md; do
  cp -R "$REPO_ROOT/$part" "$COPY/$part"
done
if ! bash "$COPY/scripts/build-agent-skills.sh" --check >/dev/null 2>&1; then
  fail "control: build-agent-skills.sh --check fails on the unmodified copy, so the drift case below proves nothing"
else
  pass "control: the unmodified copy passes build-agent-skills.sh --check"
fi
printf '\nA line the generator never wrote.\n' >> "$COPY/.claude/skills/task-init/SKILL.md"
H="$TMP/h6"
rc=$(run_in "$H" "$COPY/scripts/sync-workflow-slash-commands.sh")
wrote="$(find "$H" -type f 2>/dev/null | head -1)"
if [ "$rc" = "0" ]; then
  fail "a drifted .claude/skills installed anyway (exit 0)"
elif ! grep -q 'Fix: ./scripts/build-agent-skills.sh' "$TMP/out.txt"; then
  fail "the drift refusal does not print the fix command: $(tail -2 "$TMP/out.txt" | tr '\n' ' ' | cut -c1-160)"
elif [ -n "$wrote" ]; then
  fail "the drift refusal came after a write: ${wrote#$H/}"
else
  pass "a drifted .claude/skills is refused before any write, with the fix command named"
fi
H="$TMP/h6b"
rc=$(run_in "$H" "$COPY/scripts/sync-workflow-slash-commands.sh" --no-skills)
[ "$rc" = "0" ] && ! grep -q 'Skills check' "$TMP/out.txt" \
  && pass "--no-skills skips the skills check (the drifted copy installs its commands, exit 0)" \
  || fail "--no-skills: exit $rc, or the skills check ran anyway"
# A PATH that has every tool on this machine except python3.
NOPY="$TMP/nopy"; mkdir -p "$NOPY"
IFS=: read -ra path_dirs <<<"$PATH"
for d in "${path_dirs[@]}"; do [ -d "$d" ] && ln -s "$d"/* "$NOPY"/ 2>/dev/null; done
rm -f "$NOPY"/python3*
if PATH="$NOPY" command -v python3 >/dev/null 2>&1 || ! PATH="$NOPY" command -v bash >/dev/null 2>&1; then
  fail "harness: could not build a PATH without python3 that still has bash"
else
  H="$TMP/h6c"
  rc=$(PATH="$NOPY" run_in "$H" "$COPY/scripts/sync-workflow-slash-commands.sh")
  if [ "$rc" != "0" ]; then
    fail "without python3 the install stopped (exit $rc): $(tail -2 "$TMP/out.txt" | tr '\n' ' ' | cut -c1-160)"
  elif ! grep -q 'skills not checked: python3 absent' "$TMP/out.txt"; then
    fail "without python3 the install continued without naming the skipped check"
  elif [ "$(skills_in "$H/.claude/skills")" != "$SKILL_N" ]; then
    fail "without python3 the install wrote $(skills_in "$H/.claude/skills") skills, want $SKILL_N"
  else
    pass "without python3 the install prints 'skills not checked: python3 absent' and continues"
  fi
fi

# 7. The wizard's everyday option installs the minimal skills (set_profile minimal filters
#    them), so its label must not promise every skill.
label="$(grep -E '"Everyday loop\|' "$SYNC" | head -1)"
arm="$(grep -E '^[[:space:]]+1\) set_profile ' "$SYNC" | head -1)"
if [ -z "$label" ] || [ -z "$arm" ]; then
  fail "the wizard's everyday option or its case arm is gone; the label check lost its subject"
elif printf '%s' "$arm" | grep -q 'set_profile minimal' && printf '%s' "$label" | grep -qi 'all skills'; then
  fail "the wizard labels the minimal-profile option 'all skills': $label"
else
  pass "the wizard's everyday option does not promise every skill"
fi

# 8. The command targets are opt-in (C3). Checked against the no-flag run of check 1, against a
#    no-flag dry run, and then one opt-in flag at a time.
CMD_TARGETS=(.claude/commands .codex/prompts .cursor/commands)
MIN_N="$(grep -l 'x-wos-profiles: \[[^]]*minimal' "$REPO_ROOT"/commands/*.md 2>/dev/null | wc -l | tr -d ' ')"
present=""
for t in "${CMD_TARGETS[@]}"; do [ -e "$TMP/h1/$t" ] && present="$present ~/$t"; done
[ -z "$present" ] \
  && pass "a no-flag install writes nothing to ~/.claude/commands, ~/.codex/prompts or ~/.cursor/commands" \
  || fail "a no-flag install wrote command files to:$present"
H="$TMP/h8"
rc=$(run_in "$H" "$SYNC" --dry-run)
hits="$(grep -cE '\.claude/commands|\.codex/prompts|\.cursor/commands' "$TMP/out.txt")"
[ "$rc" = "0" ] && [ "$hits" = "0" ] \
  && pass "a no-flag --dry-run lists no write to the three command targets" \
  || fail "a no-flag --dry-run (exit $rc) names a command target on $hits line(s): $(grep -E '\.claude/commands|\.codex/prompts|\.cursor/commands' "$TMP/out.txt" | head -2 | tr '\n' ' ' | cut -c1-160)"
for pair in --claude-commands:.claude/commands --codex-prompts:.codex/prompts --cursor-commands:.cursor/commands; do
  flag="${pair%%:*}"; t="${pair#*:}"
  H="$TMP/h8${flag}"
  rc=$(run_in "$H" "$SYNC" --no-skills "$flag")
  n="$(find "$H/$t" -maxdepth 1 -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
  others=""
  for o in "${CMD_TARGETS[@]}"; do [ "$o" != "$t" ] && [ -e "$H/$o" ] && others="$others ~/$o"; done
  if [ "$rc" != "0" ]; then
    fail "$flag exited $rc: $(head -1 "$TMP/out.txt" | cut -c1-120)"
  elif [ "$n" != "$MIN_N" ]; then
    fail "$flag wrote $n command file(s) to ~/$t, want the $MIN_N minimal ones"
  elif [ -n "$others" ]; then
    fail "$flag also wrote:$others"
  else
    pass "$flag writes the $MIN_N minimal command files to ~/$t and no other command target"
  fi
done

# 9. --clean-orphans in the three command targets (C1, C2). Five files planted in each: two are
#    Fhorja's (a current command, and a retired one whose name no longer exists in commands/),
#    and three are the user's (an unrelated note with no frontmatter, a file named like a Fhorja
#    command whose frontmatter has no x-wos-profiles line, and a copy of a Fhorja command saved
#    under another name, so its frontmatter name is not its basename). Only Fhorja's may go.
H="$TMP/h9"
plant_cmds() {
  local t d
  for t in "${CMD_TARGETS[@]}"; do
    d="$H/$t"; rm -rf "$d"; mkdir -p "$d"
    cp "$REPO_ROOT/commands/task-init.md" "$d/task-init.md"
    sed 's/^name: task-init$/name: retired-for-test/' "$REPO_ROOT/commands/task-init.md" > "$d/retired-for-test.md"
    printf '# my notes\n' > "$d/my-notes.md"
    printf -- '---\nname: review-hard\ndescription: my own review prompt\n---\nbody\n' > "$d/review-hard.md"
    cp "$REPO_ROOT/commands/task-init.md" "$d/my-task-init.md"
  done
}
USER_FILES="my-notes.md my-task-init.md review-hard.md"
# Only the five planted names are compared, so a run that also installs command files into a
# target cannot pass or fail this check by what the install added.
left_in() { ls "$H/$1" 2>/dev/null | grep -xE 'my-notes\.md|my-task-init\.md|retired-for-test\.md|review-hard\.md|task-init\.md' | sort | tr '\n' ' '; }
all_left() { local t out=""; for t in "${CMD_TARGETS[@]}"; do out="${out}[$t] $(left_in "$t")"; done; printf '%s' "$out"; }
ALL5="$(for t in "${CMD_TARGETS[@]}"; do printf '[%s] my-notes.md my-task-init.md retired-for-test.md review-hard.md task-init.md ' "$t"; done)"
USER3="$(for t in "${CMD_TARGETS[@]}"; do printf '[%s] %s ' "$t" "$USER_FILES"; done)"

plant_cmds
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans)
listed=0
for t in "${CMD_TARGETS[@]}"; do grep -qF "$H/$t/task-init.md" "$TMP/out.txt" && listed=$((listed + 1)); done
userlisted="$(grep -cE "/(my-notes|my-task-init|review-hard)\.md" "$TMP/out.txt")"
if [ "$rc" != "0" ] || [ "$(all_left)" != "$ALL5" ]; then
  fail "--clean-orphans without a confirmation removed something (exit $rc): $(all_left | cut -c1-200)"
elif [ "$listed" != "3" ]; then
  fail "--clean-orphans without a confirmation listed the Fhorja command file in $listed of 3 targets"
elif [ "$userlisted" != "0" ]; then
  fail "--clean-orphans listed a user's file for deletion ($userlisted line(s))"
else
  pass "--clean-orphans without a confirmation lists Fhorja's command files in all three targets, no user file, and removes nothing"
fi
plant_cmds
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans --yes --dry-run)
[ "$rc" = "0" ] && [ "$(all_left)" = "$ALL5" ] \
  && pass "--clean-orphans --yes under --dry-run removes nothing from the command targets" \
  || fail "--clean-orphans --yes --dry-run (exit $rc) left: $(all_left | cut -c1-200)"
plant_cmds
rc=$(run_in "$H" "$SYNC" --no-skills --clean-orphans --yes)
[ "$rc" = "0" ] && [ "$(all_left)" = "$USER3" ] \
  && pass "--clean-orphans --yes removes Fhorja's command files from all three targets and keeps every user file" \
  || fail "--clean-orphans --yes (exit $rc) left: $(all_left | cut -c1-240); want only $USER_FILES in each"
plant_cmds
rc=$(run_in "$H" "$SYNC" --no-skills --claude-commands --clean-orphans --yes)
c="$H/.claude/commands"
if [ "$rc" != "0" ]; then
  fail "--claude-commands --clean-orphans --yes exited $rc"
elif [ ! -f "$c/task-init.md" ] || [ -e "$c/retired-for-test.md" ]; then
  fail "with --claude-commands, ~/.claude/commands should keep task-init.md and lose the retired command: $(left_in .claude/commands | cut -c1-160)"
elif [ ! -f "$c/my-notes.md" ] || [ ! -f "$c/my-task-init.md" ] || [ ! -f "$c/review-hard.md" ]; then
  fail "with --claude-commands, a user's file left ~/.claude/commands: $(left_in .claude/commands | cut -c1-160)"
elif [ "$(left_in .codex/prompts)" != "$USER_FILES " ] || [ "$(left_in .cursor/commands)" != "$USER_FILES " ]; then
  fail "with --claude-commands, the two targets left opt-in kept a Fhorja file or lost a user file: $(all_left | cut -c1-200)"
else
  pass "while --claude-commands keeps ~/.claude/commands a target, --clean-orphans removes only its retired Fhorja file there"
fi

# 10. Every --cursor-* flag accepted before 2.2.0 still parses (R3).
for args in "--cursor-only" "--cursor-skills" "--cursor-dir=$TMP/cd" "--cursor-dir $TMP/cd"; do
  # shellcheck disable=SC2086
  rc=$(run_in "$TMP/h10" "$SYNC" --dry-run --no-skills $args)
  [ "$rc" = "0" ] && pass "R3: \`${args%% *}\` still parses ($(printf '%s' "$args" | sed "s#$TMP#<tmp>#"))" \
    || fail "R3: \`$args\` is refused now (exit $rc): $(head -1 "$TMP/out.txt" | cut -c1-120)"
done

echo
if [ "$fails" -eq 0 ]; then echo "test-install-destinations: all $checks checks passed"; exit 0
else echo "test-install-destinations: $fails of $checks check(s) FAILED"; exit 1; fi
