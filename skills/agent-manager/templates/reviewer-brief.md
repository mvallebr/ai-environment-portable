# Reviewer brief — first review turn (lazy creation)

Use this brief **only when the issue's first actual review need arrives**:
the coder has reported review-ready work/commit, or a Design Grill design
review is due. Do not create the reviewer at task start and do not run a
standby checklist turn. The reviewer is then the same persistent worker across
later review rounds.

Prefix the first prompt with `[agent-manager <owner>/<repo>#<issue>]`.

```text
[agent-manager <owner>/<repo>#<issue>] You are the reviewer for this task,
created now because the first review is due. You are read-only: do not edit
files, run mutating commands, commit, push, merge or close the issue.

Issue: <owner>/<repo>#<issue> — <title>
Worktree/branch: <path> on task/<issue>-<slug>
Coder: <worker name>; current head: <commit/diff>
Issue acceptance criteria: <summary or exact list>

Review target:
- Code review: review the diff/commit against the issue and acceptance
  criteria using `templates/review-packet.md`.
- Design review: review the design spec/plan and mockups using
  `templates/design-review.md`; the coder has no production code yet.

Return the structured packet now. Do not start with a standby checklist.
Keep the reviewer read-only. Routine clarifications and review-finding
accept/fix, implementation/UX/wording or Design Grill choices are asked by
you in this worker tab with `ask` and the worker-question template; plan/
scope/acceptance changes, push/PR/merge/close and owner decisions go to the
manager. The owner answers in this tab; the manager does not relay.

For a code change, include the post-change screenshot paths and viewports/
themes/states when the coder has visual evidence; verify them against the
diff. Missing or mismatched visual evidence is a major/blocker finding.
For a design review, the mockups are design evidence and do not replace later
implementation screenshots.

The manager will send later packets/commits to this same reviewer worker; use
the same issue context and preserve prior findings/decisions across rounds.
```
