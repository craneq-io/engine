# Program delivery
Source rule for the company Program department's `program-delivery` harness contract. It applies to every
development run in this repo. The block between the markers is the canonical contract, carried verbatim; the
sections after it adapt the contract to this repo and never loosen it.

<!-- yurei:source-contract:program-delivery -->
For development work, identify the linked product thread and the user outcome/value it advances, or explicitly
classify maintenance. Name the owning agent or role, the smallest next delivery step, and current evidence.
Give a target delivery date only with its basis; otherwise report it as unknown and name the next checkpoint.
Keep merged, independently proven and released states distinct. Do not claim delivery from code changes alone.
Program department inquiries are internal requests to the owning agent. Answer them through the project's own
process and advertised scoped Program tools, or the supported program CLI at executable absolute runtime YUREI_BIN.
Never assume bare yurei exists, guess tools or call arbitrary RPC from a sandbox. Missing runtime capabilities
become assigned internal repairs; do not install host software or ask the operator routine delivery/parity questions.
Prioritize valuable undelivered outcomes and stale commitments. Preserve HALT, leases, independent review,
credential/permission boundaries, money/external-commitment/irreversible-data/legal gates and containers-only rules.
A reversible preflight, parity or build-route repair is not a project hold. Diagnose and repair or dispatch an
internal owner within current authority and budgets; if that path remains blocked, continue other eligible linked
work. Record the blocker, owner, evidence and next checkpoint, then recheck it. Preserve real quota and permission
guards; a repeated status reminder alone is not delivery.
<!-- yurei:source-contract:end -->

## How this repo applies it

- **Program tools.** Use a Program tool only when the session advertises it as a scoped MCP tool. Otherwise use the
  program CLI at the absolute path in the runtime's `YUREI_BIN`. First check that `YUREI_BIN` is set, is an
  absolute path and is executable. Then confirm the subcommand with `"$YUREI_BIN" help program`. Never copy a path
  from an earlier run, a file or a handoff.
- **Supported program commands.** `"$YUREI_BIN" program status` reads thread outcomes, owners, checkpoints, proof and
  open questions. `"$YUREI_BIN" program commitment` records the owning agent's delivery facts: the target goes in
  `--target` with its `--basis`, or the next checkpoint goes in `--checkpoint`. It never claims proof or release.
  `"$YUREI_BIN" program run` queues delivery questions to owning agents and keeps project HALTs. Use only the flags
  that `help` lists.
- **Missing capability.** If `YUREI_BIN` is unset or not executable, or the program command or tool is not offered,
  record it as a blocker with its owner, evidence and next checkpoint. Route the repair to its internal owner through
  the project's existing writers (ticket, progress report or chat question to the owning department). Never install
  a tool, build on the host, or ask the operator about it.
- **Delivery states.** Merged means on `main`. Independently proven means the queued native gate and a separate
  review passed for that exact commit. Released means the project's release step recorded it. Report each state
  apart, with its evidence. A pushed branch or an open PR is none of them.
- **Build route.** Gates run only through the yurei build queue, as `CLAUDE.md` § Native build command describes. A
  failed or missing queue route is a reversible build-route repair, not a project hold, and never a reason to run the
  gate on the host.
- **Records.** Decisions, tickets, ledgers and commitments change only through their own writers (Yureisha MCP tools
  or the supported CLI). Never hand-edit a ledger, a managed config or a generated harness block, and never invent a
  delivery date.
- **Public text.** This repo is public. Delivery notes in commits, PRs and repo files carry no internal ids (run,
  job, ticket, Decision), spend or host paths (see `yurei-untrusted-contributions.md` rule 7).

All other rules in `.claude/rules/` and `CLAUDE.md` stay in force. A repository rule may be stricter than this one.
A repository rule that loosens it is a conflict to raise with the operator, never a licence.
