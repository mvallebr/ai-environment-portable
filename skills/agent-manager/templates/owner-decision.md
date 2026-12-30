# Owner decision request — one issue at a time

Use this package when an issue reaches a point that needs the owner's
authority: landing finished work (push, PR with `Closes #N`, merge, close,
worktree cleanup, publish), choosing between landing options, accepting
remaining findings/risks, closing without merge, or a scope change beyond the
worker brief. Routine review findings, implementation details, choices inside
the task brief, and a one-line permission to open an issue never use this
package; a permission question follows the manager skill's **Issue policy**.

## Rules

- Ask **one issue only**, in the turn that issue reaches the decision point.
  If another request is already awaiting an answer, queue this one; name only
  the queued issue ids (a status, not a list of asks) and ask it next — oldest
  first — as soon as the previous decision is resolved. A later decision for
  the same issue is a new request with new evidence, asked only after the
  previous one is resolved.
- Never combine several issues into a numbered "approvals pending" list, a
  shared yes/no, or a single "ok". Status reports may summarize several issues;
  decision requests may not.
- Collect the evidence first: the coder completion report, the reviewer packet,
  the commit/diff, check output and known risks. Never ask with placeholders
  (`<sha>`, "checks passed") or missing findings.
- The decision is the owner's; execution belongs to the manager and workers
  after approval. Never phrase the ask as the owner pushing, opening or
  merging the PR, closing the issue, cleaning the worktree or publishing.
- If the answer is ambiguous or changes the action, restate the exact action
  you will take and ask one clarification for that issue before executing.
- Record the ask and answer in `templates/issue-state.md`; never send a second
  request for the same issue while the first is unanswered.

## Request shape

```text
Decision request — <owner>/<repo>#<issue> — <title> (one issue only)

What was done, by area:
- <area>: <change and outcome>
- ...

Evidence:
- Branch: `task/<issue>-<slug>` (base `<base>`), worktree `<path>`
- PR: #<n> <url> | not opened yet
- Head: `<sha>`
- Commits: `<sha>` <subject>; ...
- Diff: <N files, +A/−D>; files: <path>, <path>, ...
- Checks: `<command>` — <result and evidence>; not run: <why>
- Review rounds: R<N> <reviewer/model> score <x>/<gate> <verdict>; ...
- Findings remaining: [blocker|major|minor|nit] `<file:line>` — <problem> —
  <status>; none
- Risks/limitations: <known risk or unverified surface>; none
- Decisions taken during implementation: <decision — why>; none
- Follow-ups (not created): <title — why>; none

Decision needed: <one exact action for this issue, phrased as authorization
for the manager/workers, e.g. "authorize me to push <sha> to
task/<issue>-<slug>, open the PR with Closes #N, merge it into <base>, close
the issue and remove the worktree after merge">
Recommendation: <option — reason> (optional)
Options: A <recommended landing> | B push + PR only | C hold | D request
changes | E close without merge — include only real alternatives.

If you approve: <the manager/workers execute the approved actions in order,
verify them, update the issue/ledger and report the result; write the close
report only when the issue actually lands>
If you hold: <no push, PR, merge or close; the issue stays waiting-owner with
the branch and commits untouched; workers <keep warm/stop>; other issues keep
working>
If you want changes: <findings go to the coder, a new commit is reviewed, and
the landing request is asked again with the new evidence; nothing lands now>

The decision is yours; the manager and workers execute it after approval. You
do not run git push, open or merge the PR, close the issue or clean up.
```

Scale the evidence to the issue, but never omit a field that could change the
decision. Put the request in the manager chat and keep the durable copy in the
issue state; a hold is a decision and is recorded like one.
