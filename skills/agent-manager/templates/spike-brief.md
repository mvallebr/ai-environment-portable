# Spike brief — researcher

Prefix the first prompt with `[agent-manager <owner>/<repo>#<issue>]`.

```text
[agent-manager <owner>/<repo>#<issue>] This is a SPIKE — a time-boxed
investigation. The deliverable is a decision report, not production code.

Questions to answer:
1. <question>
2. <question>

Timebox: <e.g. 2h / 20 tool calls / budget>
Success criteria: <what makes the answer decision-ready>
Non-goals: do not change production code; throwaway prototypes only in
spike/<slug> worktree/branch (<path>).

Explore the code/evidence, test hypotheses cheaply, and return a report with:
findings + evidence (file:line, commands, sources), options with trade-offs,
recommendation, cost/risk, and proposed follow-up issues (do not create them).
For a clarification or routine direction question, ask the owner directly in
this worker pane with a compact `ask` form (`templates/worker-question-ask.html`);
if `ask` is unavailable, write the question here and end the turn, and continue
after the owner replies here. Do not ask the manager to relay. If the question
changes the spike plan/acceptance or asks for push/merge/publish, report it to
the manager; those are manager-owned owner decisions.

Stop and ask if the question cannot be answered within the timebox.
```
