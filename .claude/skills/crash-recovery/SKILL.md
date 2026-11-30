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
