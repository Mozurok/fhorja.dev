# ADR-0252: The spine is the release eval gate

- **Status**: Accepted
- **Date**: 2026-12-03
- **Tags**: evals, release, spine, run-spine-evals, record, grader, opus-5-5, adr-0019, adr-0212
- **Supersedes**: nothing. It replaces the per-release rule in `evals/README.md` `## Cadence`, which no ADR decided.

## Context

`evals/README.md` said: run all 148 scenarios before tagging a release, and a failure blocks the
release. Nobody ever did it.

- No tag met the rule. Before this release the scenario History lines held one graded run
  (2026-09-23), none for v2.0.0 or v2.1.0.
- Only 10 scenarios have a runner. `evals/scripts/run-spine-evals.py` runs the ones listed in
  `evals/spine-evals.json` against a named model command and records one History line per
  scenario. The other 138 are manual walks, and ADR-0019 says a batch run of all of them is not
  planned.
- A rule that is never kept teaches the reader that the release rules are optional.

The maintainer decided on 2026-12-03 to replace the rule with one the project can run (the
release task's locked D-5, kept in the maintainer's local task memory). Two other decisions of the
same task shape the gate: document age does not block a release (D-4: ADR-0171 and ADR-0212 stand, so
`scripts/check-doc-currency.sh` stays advisory), and provisional ADR decisions are confirmed in
the ADRs themselves (D-3).

The baseline was recorded before any edit of that release, on staging main `5278e853`, run
`20261203T213114Z-633fae` of 2026-12-03, with `claude-opus-5-5` as both model and grader. It
passed 7 of 10. Scenarios 137, 144 and 145 failed (5 of 6, 3 of 7 and 4 of 10 criteria).

## Decision

Before a release is tagged, the 10 spine scenarios of `evals/spine-evals.json` are run with
`evals/scripts/run-spine-evals.py --record` on a clean tree, with Opus 5.5 (`claude-opus-5-5`) as the
model and a grader named by `--grader-label`, twice: once on the tree before the release's edits
(the baseline) and once on the committed release tree (the rerun). The gate is not 10 of 10. It
passes when no scenario that passed in the baseline fails in the rerun, and the History lines of
both runs are recorded in the scenario files. A scenario that failed in the baseline may still
fail; the release notes list it with both results.

A scenario that passed in the baseline and fails in the rerun is run four more times on each tree,
without `--record`. The release notes give both pass counts out of five, and the maintainer decides at
merge whether the difference is a regression. One run cannot tell a regression from sampling
variance: on 2.2.0, scenario 08 passed 4 of 5 on the baseline tree and 2 of 5 on the release tree,
and every miss on either tree was a format criterion no edit of that release touched.

- A clean tree is the runner's own precondition (exit 5 otherwise), so a run never grades
  uncommitted work.
- A scenario that ends in ERROR or SKIPPED writes no History line and does not count as a pass;
  the run is repeated for that scenario, never averaged with a voided one.
- Other models are optional extra evidence. They do not replace the Opus 5.5 runs.
- The offline lab under `evals/lab/` is outside the gate. It pins `codex-cli 0.160.0` on purpose,
  and moving that pin is a separate decision taken after reading the Codex changelog.
- The 138 manual scenarios stay a regression net to walk when their command changes. They no
  longer block a tag.

## Consequences

### Positive

- The release rule is one the project has actually run: the baseline above exists, and the rerun
  uses the same command line.
- A regression is defined against a measured starting point instead of an ideal score, so a known
  failure does not block every release until it is fixed.
- The History lines name model, grader, verdict and failed criteria, so a later reader can check
  the gate from the repository alone.

### Negative

- Ten scenarios cover the spine and the attended chain, not the other 88 commands. A regression in
  a command outside the spine can ship.
- Each release run costs model time on Opus 5.5, twice. The cost was not measured as a number.
- A scenario that failed in the baseline can keep failing across releases without blocking one. The
  release notes listing it is the only pressure to fix it.
- The grader is a model. Its verdict is evidence to read, as `evals/README.md` says, not a proof.

### Neutral

- The scenario count marker in `evals/README.md` stays, because the corpus still has 148 scenarios
  for the manual walk.

## Alternatives considered

### Alternative 1: keep "run all scenarios" and run them

- It would keep the strongest wording.
- Rejected: 138 scenarios have no runner, ADR-0019 rejected a batch runner, and the rule had not
  been met at any tag. Keeping it would keep a rule nobody follows.

### Alternative 2: the spine plus scenarios 01 and 03

- The first plan of the release proposed it.
- Rejected as redundant: 01 and 03 are already two of the 10 spine scenarios.

### Alternative 3: require 10 of 10

- It is the simplest pass rule.
- Rejected: the baseline on unchanged main passed 7 of 10, so the rule would block a release for
  failures the release did not cause.

## References

- `evals/README.md` `## Cadence` (the rule) and `## Running the spine set against a model` (how).
- `evals/spine-evals.json`, `evals/scripts/run-spine-evals.py`.
- [ADR-0019](./0019-llm-as-judge-eval-layer.md): the judge layer, and no batch run of every scenario.
- [ADR-0171](./0171-an-advisory-either-fails-the-build-or-leaves-the-lint.md) and [ADR-0212](./0212-a-scan-stamp-states-what-it-covered.md): document age stays advisory.

## Notes

- Baseline History lines, run `20261203T213114Z-633fae`, model and grader `claude-opus-5-5`: 01
  PASS 7/7, 03 PASS 7/7, 08 PASS 8/8, 125 PASS 9/9, 137 FAIL 5/6, 141 PASS 5/5, 142 PASS 5/5,
  143 PASS 5/5, 144 FAIL 3/7, 145 FAIL 4/10.
- Rerun History lines on the 2.2.0 release commit, run `20261203T235017Z-2e3741`, same model and
  grader: 01, 03, 125, 141, 142 and 143 PASS as in the baseline; 08 FAIL 7/8 (no `### Artifact
  changes` section in the strict run); 137 FAIL 5/6, 144 FAIL 2/7, 145 FAIL 5/10.
- Scenario 08 repeats, no `--record`: baseline tree PASS, PASS, PASS, UNCERTAIN (4 of 5 with the
  recorded run); release tree FAIL, UNCERTAIN, PASS, PASS (2 of 5 with the recorded run). The misses
  were criterion 5 (a Handoff block without its `### Handoff` heading), 6 and 8. Two bisect builds,
  one without the directive rewrite and one without the new Adaptive handoff sentence, each passed 1
  of 2, so neither edit alone explains the misses. This repeat rule rests on a provisional decision
  of the 2.2.0 task, for the maintainer to confirm.
