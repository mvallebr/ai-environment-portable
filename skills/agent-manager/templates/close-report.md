# Close report — task

```text
Task: <owner>/<repo>#<issue> — <title>
Outcome: merged | closed without merge | cancelled
Branch/PR: <branch> / <PR link>
Head commit: <sha>
Owner decision: <exact action authorized> — asked/answered <timestamps>

What changed:
- <file/area — summary>

Checks:
- <command> — <pass/fail/evidence>

Review rounds:
- Round <N>: <reviewer harness/model> — score <score> — <verdict>
- Reviewer created lazily at: <first code/design review timestamp or n/a>
- Handoffs: <old → new (reason)>

Decisions taken during implementation:
- <decision — why>
Known risks/limitations:
- <risk or unverified surface>

Follow-ups suggested (not created):
- <title> — <why>

Sessions:
| role | worker | harness/model | session ref | resume |
|---|---|---|---|---|
| coder | ... | ... | ... | ... |
| reviewer | ... | ... | ... | ... |

- Reviewer was not created for this issue: <yes/no and why>

Workers stopped: yes/no
Worktree/branch cleaned: yes/no
```
