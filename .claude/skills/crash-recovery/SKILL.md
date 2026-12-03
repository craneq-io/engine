---
name: crash-recovery
description: Use when a ticket run ends with error_during_execution or exited(1), a process-repair ticket is held for a launch fault, or an idea ticket (item-idea-<sha>) or feature ticket (feature-<sha>) has failed or been split and a retry or split is about to be recommended. Stops repeat crashes and repeat splits.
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
tickets held by an answered decision.

Steps:
1. Before any work, follow step 1 above for this ticket. If an answered hold
   covers it, end the run with a `report_progress` note that names the decision.
   Do not retry the build or the land step.
2. If the first failing command is a build, land or tool call, record its exit
   code once, then stop. Do not re-run it with other flags or on the host.
3. Never work around a missing source or tool by installing on the host.

## Idea tickets split or retried after the operator chose drop

Pattern: an `item-idea-<sha>` ticket fails or is split twice, the brief
recommends retry or split, and the operator answers drop. Four earlier
decisions went this way. This section covers idea tickets that fail without
a launch crash. Launch crashes follow the sections above.

Steps:
1. Before recommending a second split or retry, check
   `yurei decisions -p craneq --all` for an earlier drop on an idea ticket
   with the same failure.
2. If one exists, recommend drop in `raise_decision`. State in the option
   text that drop can be undone by re-filing the idea.
3. Do not split the ticket a second time. Record the failure once with
   `report_progress` and stop.

## Feature tickets split or retried after the operator chose done or hold

Pattern: a `feature-<sha>` ticket is split twice, the brief recommends retry,
and the operator answers done or hold. Four earlier decisions went this way.
The usual cause is that the commits are already on the lane and the repo gate
already passed, so a retry or split repeats finished work.

Steps:
1. Before recommending a retry or a second split, check
   `yurei decisions -p craneq --all` and `memory_search` for an earlier
   done or hold answer on the same feature ticket. Match the feature id, and
   also the lane branch name, because a split can change the ticket id.
2. Confirm the lane commits exist and note the last gate result. If the gate
   passed on the lane head, recommend done (verify and land). If the operator
   held it, recommend hold. Do not recommend retry for either case.
3. Do not split the ticket a second time. Record the state once with
   `report_progress` and stop. Never write a split or retry recommendation as
   the default brief option when an earlier done or hold answer exists.
