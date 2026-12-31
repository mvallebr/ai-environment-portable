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
    "created_at": "<iso when created>",
    "state": "active | stopped",
    "turn_id": "<last completed turn>",
    "processed_turns": ["<turn id>", "..."]
  },
  "review": {
    "round": 2,
    "score": 9,
    "gate": 8,
    "policy_reviewer": "luna-reviewer"
  },
  "design_grill": {
    "phase": "none | exploring | owner-iteration | design-review | owner-approval | approved | implementing",
    "spec": "<path or null>",
    "mockups": "<path or null>",
    "rounds": 0,
    "owner_satisfied_at": "<iso or null>",
    "design_review": {
      "round": 0,
      "score": null,
      "gate": null
    }
  },
  "owner_decisions": [
    {
      "kind": "landing | push | pr | merge | close | cleanup | scope | publish | implementation",
      "commit": "<sha>",
      "action": "<exact action requested for this issue>",
      "state": "queued | asked | approved | held | changes-requested",
      "visual_evidence": ["<screenshot path or link>", "..."],
      "visual_evidence_note": "<non-visual or no-runnable-surface reason; null when evidence applies>",
      "queued_at": "<iso>",
      "asked_at": "<iso or null>",
      "answered_at": "<iso or null>"
    }
  ],
  "worker_questions": [
    {
      "worker": "<worker name>",
      "pane": "<pane id or null>",
      "topic": "<short topic; never the full question/options>",
      "state": "waiting | answered",
      "condition_key": "<helper condition key>",
      "turn_id": "<turn id or null>",
      "stale_ls": true,
      "asked_at": "<iso>",
      "answered_at": "<iso or null>"
    }
  ],
  "worker_check": {
    "last_run_at": "<iso or null>",
    "source": "timer | event | manual | completion | null",
    "manager_pane": "<pane id or null>",
    "actionable": ["<worker>:<reason>", "..."],
    "last_admitted_at": "<iso or null>"
  },
  "status": "active | waiting-owner | waiting-worker | closing | done",
  "next_action": "who owes the next step and what it is",
  "updated_at": "<iso>"
}
```

`processed_turns` is the set of completion turn ids you already acted on.
`ls --json` gives each created worker's current `state` and `turn_id`; an idle
worker with a turn id outside this set is finished work you have not processed.

At task start `reviewer` is `null`: the coder starts alone and the reviewer is
created lazily at the first actual review need. When created, replace the null
with its object (`name`, `harness`, `model`, `readonly`, `created_at`, `state`
(`active|stopped`), `turn_id`, `processed_turns`) and add its row to the issue
sessions comment. The `review` round/score object exists only after the
reviewer returns a packet; never create an empty reviewer/standby row.

For herdr, replace `turn_id`/`processed_turns` with the terminal's numeric
`turn` counter from `hc ls --json`; the worker identity is its name/label.

The Tern periodic check records `worker_check` and the helper's
`condition_key`/`turn_id` per worker question. Reconcile `worker_questions`
against the latest inventory on every timer/event/manual check: add a waiting
worker not recorded, mark an answered/resumed one answered, and mark the turn
processed only after acting on it. Healthy `working` workers stay inventory-only.

## Worker questions (direct in the worker pane)

A worker question is not an owner decision. This includes accepting/fixing a
review finding within the accepted brief (including Minor or Important),
implementation/UX or wording tradeoffs, Design Grill choices and routine
clarifications. Record the worker, pane, short topic and `waiting|answered`;
do not copy the question/options into chat, do not add it to the
owner-decision queue, do not fold it into an owner-decision form, and do not
answer it for the owner. The owner answers in the worker pane; the manager
receives the completion after the turn. Only manager-owned plan/scope/
acceptance exceptions and push/PR/merge/close decisions use the owner-decision
queue below; an open finding/tradeoff choice means landing is not yet at the
manager decision point.

## Design Grill phase

When the issue runs a Design Grill, record the phase, spec and mockups paths,
owner satisfaction, design review rounds/score/gate, and the implementation
owner decision in this state. The coder has no production-code commits. The
manager posts the approved spec to the issue, then asks the owner to authorize
implementation; `status` is `waiting-owner` while that decision is pending.
Design rounds use `templates/design-review.md`; code rounds later use
`templates/review-packet.md`.

## Owner decision queue

One issue per request, asked one at a time; `templates/owner-decision.md`
defines the request shape. Only manager-owned actions are recorded here;
worker questions are `worker_questions` and never enter this queue. Keep one
`owner_decisions` entry per ask and never present several issues' approvals as
one list or one question.

- If no request is unanswered, ask the issue that just reached its decision
  point.
- If one is unanswered, queue the new issue and do not ask it yet; keep its
  issue id visible in the queued-decision status.
- When the pending answer arrives, execute only the approved action for that
  issue, record it, then ask the oldest queued issue alone.
- A status report may summarize several issues; it must not present a combined
  approvals list.
