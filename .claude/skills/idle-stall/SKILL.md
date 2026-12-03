---
name: idle-stall
description: Use when a run is idle, waiting, or about to poll again without new evidence. Stops supervisor stalls.
---

# Idle stall

Pattern: the agent ends a turn or loops with "waiting", "checking again" or a
repeat poll, and nothing changed since the last check (12 supervisor stalls).

Steps:
1. Before any wait or poll, name the exact condition that must change. If it
   cannot be named, it is not a wait.
2. Poll that condition at most once per turn. If unchanged, do not poll again.
3. If blocked on a human or another department, call `raise_decision` or
   `handoff` once, then end the run with `report_progress`. Do not idle.
4. If the work is done, run the gates and end with `DONE:`. If not, take the
   next concrete step in the ticket.
