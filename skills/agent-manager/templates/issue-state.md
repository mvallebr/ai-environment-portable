# Per-issue state — manager record

Keep one record per active issue. The durable copy lives in the issue's
`<!-- agent-manager:sessions -->` comment; the local ledger
(`~/.local/state/agent-manager/ledger.jsonl`, outside every repository) holds
one JSON object per update. This is a cache: rebuild it from the issue and
`<adapter> ls` if lost.

## Ledger row (JSONL)

```json
{
  "repo": "owner/repo",
  "issue": 42,
  "worktree": "~/git/repo-worktrees/42-slug",
  "branch": "task/42-slug",
  "base": "main",
  "head": "<commit sha>",
  "push": "local-only | pushed:<sha> | pr-open:<number> | merged",
  "pr": "<number or url or null>",
  "coder": {
    "name": "repo-42-coder",
    "harness": "omp",
    "model": "minimax/DeepSeek-Flash:max",
    "readonly": false,
    "turn_id": "<last completed turn>",
    "processed_turns": ["<turn id>", "..."]
  },
  "reviewer": {
    "name": "repo-42-reviewer",
    "harness": "omp",
    "model": "openai-codex/gpt-6-luna",
    "readonly": true,
    "turn_id": "<last completed turn>",
    "processed_turns": ["<turn id>", "..."]
  },
  "review": {
    "round": 2,
    "score": 9,
    "gate": 8,
    "policy_reviewer": "luna-reviewer"
  },
  "approvals": [
    {"kind": "push-merge", "commit": "<sha>", "state": "pending | approved | rejected", "asked_at": "<iso>"}
  ],
  "status": "active | waiting-owner | waiting-worker | closing | done",
  "next_action": "who owes the next step and what it is",
  "updated_at": "<iso>"
}
```

`processed_turns` is the set of completion turn ids you already acted on.
`ls --json` gives each worker's current `state` and `turn_id`; an idle worker
with a turn id outside this set is finished work you have not processed.

For herdr, replace `turn_id`/`processed_turns` with the terminal's numeric
`turn` counter from `hc ls --json`; the worker identity is its name/label.

## Owner status block

When several issues wait on the owner, report them as one numbered list:

| # | Issue | Worker | Commit | Decision needed | Consequence |
| --- | --- | --- | --- | --- | --- |
| 1 | owner/repo#42 | repo-42-coder | `<sha>` | push `task/42-slug` + open PR | review can start on remote commit |
| 2 | owner/repo#43 | repo-43-reviewer | `<sha>` | merge PR #17 / close | close report and cleanup |
| 3 | owner/repo#44 | repo-44-coder | `<sha>` | decide scope change | worker stays blocked |

Each row is a separate approval; never ask a single yes/no for all of them.
