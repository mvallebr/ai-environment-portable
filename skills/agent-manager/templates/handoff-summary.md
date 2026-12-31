# Handoff summary — harness/model change

Seed the replacement worker's first prompt with this summary. For a
reviewer that was never created (the normal task start), use the new policy
route on the first review turn instead of a handoff.

```text
[agent-manager <owner>/<repo>#<issue>] You are replacing <old-worker>
(<old harness/model>) as <role> for this task.

Reason for change: <policy fallback | quota/rate limit | user requested harness>
Quota recovery: <not a quota handoff | manual switch+retry declined/unavailable/failed>

Task: <owner>/<repo>#<issue> — <title>
Worktree/branch: <path> on task/<issue>-<slug>
Current head/diff: <commit sha / PR / diff summary>

Acceptance criteria:
1. <criterion>
2. <criterion>

Prior rounds:
- Round <N>: <coder change> → reviewer <old> <score> <verdict>
- ...

Open findings / questions still to resolve:
- <file:line — issue — status>
- ...

Decisions already made (do not relitigate):
- ...

What the new <role> must do now:
<review the current diff / continue implementation / specific question>

Previous session reference: <harness session id/path or worker name>
```
