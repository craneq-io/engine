---
name: crash-recovery
description: Use when a ticket run ends with error_during_execution, or a process-repair ticket is held for a launch fault. Stops repeat crashes.
---

# Crash recovery

Pattern: runs end `ticket: error_during_execution` with $0.00 spent. The agent
never started. Typical cause: "native launch requires an exact selected account",
or the controller, MCP tools or `yurei build` are not reachable from the pod.

Steps:
1. Check `yurei decisions -p craneq --all` and `memory_search` for an answered hold
   on the same cause. If one exists, follow it. Do not re-raise it.
2. If the first tool call fails the same way as the earlier crashes, stop. Call
   `report_progress` with the error text and the earlier run ids, then end the run.
3. Do not retry the same launch, split the ticket, or re-ready it. Repeats add
   crashes and no information.
   Seen on `process-repair-4901ea1fb6d334ac-1`: 16 crashes across decisions
   d6, d14 and d19. The operator's answers keep the ticket held until the
   controller and CLI versions match. Do not dispatch it again without that repair.
4. Raise one decision with `raise_decision` only if no answer exists. Name the
   repair (select the exact account, or restore the socket path).

## Runs that end `ticket: exited(1)`

Pattern: the run exits with code 1 and $0.00 spent, often on feature or idea
tickets held by an answered decision (for example the harness bundle 1.1.0 hold).

Steps:
1. Before any work, run `memory_search` and `yurei decisions -p craneq --all` for
   the ticket. If an answered hold covers it, end the run with a `report_progress`
   note that names the decision. Do not retry the build or the land step.
2. If the first failing command is a build, land or tool call, record its exit
   code once, then stop. Do not re-run it with other flags or on the host.
3. Never work around a missing source or tool by installing on the host.
