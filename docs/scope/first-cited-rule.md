# First cited federal rule: 26 U.S.C. § 7703(a), 2024 edition

Status: scope for review (ticket orch-987b359c, theme `cited-rule`). Written 2026-12-01 by the product department.
Re-verified and corrected 2026-12-01 for ticket orch-2355050c (section 10).
Re-verified again 2026-12-01 for ticket orch-b6ec5984 and proposed for `main` (section 11).
This file changes no engine code. It fixes what a second reviewer reproduces and what stays out of scope.

## 1. Choice

The first cited rule is **§ 7703(a), determination of marital status**, through the entry point
`CraneQ.US.IRC.Section7703.evaluate2024`.

Why this rule and not another entry point already on `main`:

| Candidate | Sources to pin | Reason it is not first |
| --- | --- | --- |
| **§ 7703(a)** `evaluate2024` | 1 GovInfo granule | Chosen. One artifact, no inflation table, no money units. The roadmap names it as the start (docs/strategy note on branch `yurei/orch-2ceb6451`). Its domain review (feature-145692700866) is already in `next` by operator ruling. |
| § 63(c) `basic2024`, `standard2024` | Code text plus Rev. Proc. 2023-34 | Needs two artifacts and an IRS inflation table. Pub. L. 119-21 amends § 63(c) for years after 2024, so it fits the `historical-replay` theme better. |
| § 1001(a) `realized2024` | 1 granule | Applies to all taxpayers, not only individuals. Composes with `PropertyBasis`, which has five more sources. |
| `PropertyBasis`, `Form8949` | 5 to 6 sources | Broadest source set. Form 8949 is a reporting worksheet, not a rule of the Code. |

A second scope, `docs/scope/first-amended-rule-section-63c.md` on branch `yurei/orch-2d316d13`, picks § 63(c)
because it has an enacted amendment. That test belongs to the `historical-replay` theme, and the operator placed that
work under feature-70626e9f3ac4. For the `cited-rule` theme the first rule stays § 7703(a). The choice is reversible.
The agent proceeds with § 7703(a) unless the operator names another rule (section 11 explains where).

§ 7703(a) sits in subtitle F, but it states its own reach: part V of subchapter B of chapter 1 (the individual
income tax) and provisions that refer to subsection (a). The engine models only that reach.

## 2. Provision, edition, period and artifact

| Field | Value |
| --- | --- |
| Provision | 26 U.S.C. § 7703(a)(1) and (a)(2) only |
| Source edition | United States Code, 2024 edition, "current through 2025-01-06" (manifest field `current_through`) |
| Publisher | Office of the Law Revision Counsel, distributed by GPO GovInfo |
| GovInfo granule | `USCODE-2024-title26-subtitleF-chap79-sec7703` |
| Artifact SHA-256 | `e88d61d4c0c8709e650c77ae37a3a9b123b828a85d9407e0dbc58f31df811938` (5,649 bytes) |
| Statute-text SHA-256 | `f900e8c0bd2df2be1e63ea2c50c8779b461c8596df8828223d3d706766351abe` (manifest field `statute_html_sha256`) |
| Source repository pin | `craneq-io/tax-sources` at `29c82c2a6699dc098388d4b09aff661f254caaa5`, file `manifests/usc/26/7703/2024.json` |
| Manifest file SHA-256 | `ff7e0fd8767c55036b4694bae427c004cebf449821fa3e7303b8f49fe1b000f0` (872 bytes, git blob `7d4b42430a3f87bd020a3e0d6a95763e46e82710`) |
| Engine coverage period | Calendar taxable year 2024 only (`TaxPeriod.calendarYear 2024`). This is an implementation choice. |
| Legal effective period of the text | **Unknown.** The manifest records `applicability_review.status: pending`, `effective_from: null`, `effective_until: null`. The domain review settles it. |

The source pin was checked on 2026-12-01: `29c82c2` is an ancestor of tax-sources `main` (11 commits behind it), and the
manifest at that revision holds the digests above. Fiscal years, and any year other than calendar 2024, are out of scope.

## 3. Engine and toolchain pins

| Pin | Value |
| --- | --- |
| Engine repository | `https://github.com/craneq-io/engine.git` |
| Engine revision | `74d36eed591e9e3b8bba77d36da080d0fc97eef4` (`main`, merge of PR #10). Rule code last changed at `a63936f`. |
| Lean toolchain | `leanprover/lean4:v4.35.0` (`lean-toolchain`), source commit `eb6cafb7290e8bd5f2937522d8d804f58f02bafc` |
| Lean source archive SHA-256 | `6747b099d03d3675f2716e7cf5924a16bfbf75822b13a3d36f51f933ffcc307b` (`toolchain/sources.lock`) |
| Build dependencies | CMake 3.31.9, pkgconf 2.5.1, OpenSSL 3.5.5, libuv 1.52.1, each pinned by SHA-256 in `toolchain/sources.lock` |
| External Lean packages | None (`lakefile.toml`) |

When the engineering ticket in section 8 lands, the engine pin moves to its merge commit. That PR updates this table
in the same change. A reviewer always reproduces the revision written here, never a moving branch.

**arm64 Darwin check.** Every dependency builds from pinned source with Apple clang in the native Darwin arm64 pod.
OpenSSL is configured as `darwin64-arm64-cc`, and the script asserts `uname -sm` is `Darwin arm64`. No dependency
lacks an arm64 Darwin build, so nothing is escalated. Branch `origin/fix/native-libuv-install-name` (`49ec07f`) is
not needed: `main` already carries its libuv install-name step, and that branch would drop the coverage check.

## 4. Callers, exclusions and unresolved facts

**Supported caller.** A caller that has already established all of these:

1. The question arises under part V of subchapter B of chapter 1, or under a provision that refers to § 7703(a).
2. The jurisdiction is US federal and the taxable year is calendar 2024.
3. Whether the individual's spouse died during that taxable year (`DeathEvidence`).
4. The relationship at the selected time, for one spousal relationship (`Relationship`): unmarried, married without a
   qualifying decree, or legally separated under a decree of divorce or of separate maintenance.

**Result.** The assessment time (year close, or time of the spouse's death) and a finding: married, treated as
unmarried, or unresolved. Missing facts return `unresolved` with the missing fact named. A wrong year or jurisdiction
returns `outsideScope`.

**Exclusions** (each needs its own rule and review):

- § 7703(b), the household tests for certain married individuals living apart.
- Filing status selection, joint return eligibility, and return preparation.
- Validity of a marriage, and the legal effect of a decree under state or foreign law.
- Timing of a death under applicable law.
- More than one spousal relationship, remarriage within the year, and conflicting evidence.
- Fiscal years and any year other than calendar 2024.
- Choosing the legally applicable edition for a given year.

**Unresolved facts** the model reports instead of guessing:

| Missing input | Result |
| --- | --- |
| Jurisdiction | `unresolved "jurisdiction"` |
| Taxable period | `unresolved "taxable period"` |
| Whether the spouse died during the year | `unresolved "spousal death timeline"` |
| Relationship at the selected time | `unresolved "relationship at the selected time"` |

**Open questions for domain review** (feature-145692700866): the effective period of the 2024 text for calendar 2024;
whether "married without a qualifying decree" and "unmarried" are the only classes a reviewer needs at the selected time;
whether the year-close default needs a separate input for a death after the year ends.

## 5. Fictional examples

All people and dates are invented. No example uses a real return, person or identifier.
The "Today" column shows where each example lives at engine `74d36ee`. Rows marked *to add* belong to the engineering ticket.

| Id | Fictional facts | Call | Expected | Today |
| --- | --- | --- | --- | --- |
| E1 | Filer A, married all of 2024, no decree, spouse alive | `evaluate2024`, no death, married w/o decree | `determined ⟨yearClose, married⟩` | `assess` only |
| E2 | Filer B, final separate-maintenance decree in force on 2024-12-31 | no death, separated under decree | `determined ⟨yearClose, treatedAsUnmarried⟩` | `assess` only |
| E3 | Filer C, spouse died 2024-10-15, married at death, unmarried at year end | death in year, `widowed` | `determined ⟨timeOfSpouseDeath, married⟩` | `assess` only |
| E4 | Filer D, spouse died in 2024 while separated under decree | death in year, separated under decree | `determined ⟨timeOfSpouseDeath, treatedAsUnmarried⟩` | `evaluate2024` |
| E5 | Filer E, spouse died 2025-01-10, after the year closed | no death in year, married w/o decree | `determined ⟨yearClose, married⟩` | *to add* |
| E6 | Filer F, moved out in March 2024, no decree | no death, married w/o decree | `determined ⟨yearClose, married⟩` | `assess` only (comment) |
| E7 | Filer G, never married | no death, unmarried | `determined ⟨yearClose, treatedAsUnmarried⟩` | `assess` only |
| E8 | Filer H, death timeline not yet established | death unresolved | `unresolved "spousal death timeline"` | `evaluate2024` |
| E9 | Filer I, no spouse death, relationship evidence missing | no death, relationship unresolved | `unresolved "relationship at the selected time"` | *to add* |
| E10 | Filer A's facts, calendar 2025 | federal 2025 | `outsideScope "taxable period"` | *to add* |
| E11 | Filer A's facts, a state jurisdiction | `other "US-XX"`, 2024 | `outsideScope "jurisdiction"` | *to add* |
| E12 | Filer A's facts, no jurisdiction given | none, 2024 | `unresolved "jurisdiction"` | *to add* |

Each example is a Lean `example ... := rfl` in `CraneQTests.lean`, so a wrong result fails the build.

## 6. The native check a reviewer runs

The reviewer runs the same check the engine author ran, at the pins above, through the Yureisha build queue only.
Nothing is installed on the host, and no hosted CI is used.

```sh
git clone https://github.com/craneq-io/engine.git && cd engine
git checkout --detach 74d36eed591e9e3b8bba77d36da080d0fc97eef4
git status --porcelain            # must print nothing
yurei build -- /bin/sh -c 'sh toolchain/native-check.sh'
```

The script refuses a dirty checkout, runs `perl toolchain/check-coverage.pl`, verifies the five source archives by
SHA-256, builds Lean v4.35.0 stage 1, and runs `lake build` on a clean `git archive` of the revision. A pass ends with:

```
job=<queue job id> engine=74d36eed591e9e3b8bba77d36da080d0fc97eef4 lean_source=eb6cafb7290e8bd5f2937522d8d804f58f02bafc
```

The reviewer also confirms the source pin without trusting this file. The manifest file has its own digest. The
artifact digest is a field inside it, so the two hashes differ:

```sh
M='repos/craneq-io/tax-sources/contents/manifests/usc/26/7703/2024.json?ref=29c82c2a6699dc098388d4b09aff661f254caaa5'
gh api "$M" --jq .content | base64 -d | shasum -a 256          # must print ff7e0fd8…00f0
gh api "$M" --jq .content | base64 -d | grep '"sha256"'        # must show e88d61d4…1938
gh api "$M" --jq .content | base64 -d | grep statute_html      # must show f900e8c0…51abe
```

Re-hashing the GovInfo page itself, if wanted, runs as a queue job, never on the host. GovInfo may republish the page;
a mismatch is recorded as a finding and never "fixed" by editing the pin.

Job `rj-1cb47245` ran this native check on `74d36eed` and printed "Build completed successfully
(11 jobs)" and the receipt line above, exit 0 (feature-66902259b914, now done). The coverage record of that receipt is
commit `f027731` on branch `yurei/feature-66902259b914`; `main` still shows `nativeCheck` as pending. The citation check
on feature-2d60d700d9bb adds a SourceRef-to-manifest step to this script when it lands; it is not on `main` yet.

## 7. Two separate records

| Record | Who writes it | Where | What it may claim |
| --- | --- | --- | --- |
| Native check | Engineering or release, from the queue receipt | `coverage/rules.json`, entry `Section7703.evaluate2024`, field `nativeCheck` (`status`, `jobId`, `engineRevision`) | The pinned revision compiled and every example holds. Nothing about legal correctness. |
| Domain review | Quality, a reviewer who did not write the rule (feature-145692700866) | Same entry, field `domainReview` (`status`, `reviewer`, `date`), plus a committed review note | Legal scope, branch-by-branch match to the cited text, effective period. No compile result. |

A pass in one record never sets or implies the other. A reviewer who reruns the native check writes a second receipt;
that is still a native result. The theme counts the rule as done only when both records hold for the same engine revision.

## 8. Proposed engineering ticket

Title: **§ 7703(a) 2024: entry-point examples for every outcome, pinned in the scope doc.**

- Add E1 to E3, E5, E6, E7 and E9 to E12 from section 5 as `evaluate2024` examples in `CraneQTests.lean`. Keep the
  existing `assess` examples.
- Change no rule code. If a new example fails, stop and file the finding; do not change the rule to fit.
- Update section 3 of this file with the merge commit, in the same PR.
- Gate through the build queue (`yurei build -- /bin/sh -c 'sh toolchain/native-check.sh'`). Record the receipt only through
  feature-66902259b914 and the coverage record; leave `domainReview` untouched.
- Out of scope: § 7703(b), other entry points, and any domain judgment.

Filed 2026-12-01 as idea `idea-79daad35` (untriaged). `yurei ticket upsert` returned `StoreError` twice, so the
proposal went in through `yurei idea --no-triage`. Horizon: next. Release: `next` (cited-rule baseline), placed when
intake turns the idea into a ticket. Section 10 records why no second item was filed.

## 9. Handoff (product to engineering, kind: spec)

Recorded here because the store refused it. On 2026-12-01 the `handoff`, `claim_ticket` and `report_progress` tools
of `yurei mcp` returned "local delivery queue write failed" on the default socket, and "yureid is not reachable" on the
console-control and agentd sockets. The same session could still write ideas with `yurei idea`.

- **To engineering:** this scope doc as the spec for idea `idea-79daad35` (section 8). Add the examples, change no rule
  code, gate in the queue, and record only `nativeCheck`.
- **To quality:** feature-145692700866 uses sections 2, 4 and 7 as the review boundary, and records only `domainReview`.
- **Ticket:** orch-987b359c. **Branch:** `yurei/orch-987b359c`, pushed. **Build or gate:** none (one Markdown file).
- **Open:** the effective period of the 2024 text (domain review); whether the queue accepts the native check command
  (feature-66902259b914); the MCP write transport for this session (idea filed with the same date).

## 10. Re-verification for orch-2355050c (2026-12-01)

Ticket orch-2355050c asked again for the first cited rule and its pinned scope. The agent kept the choice and wrote no
new scope. It re-checked every pin, fixed one wrong reviewer step, and recorded what changed since orch-987b359c.

| Pin | How the agent checked it | Result |
| --- | --- | --- |
| Engine revision | `git log origin/main` in the engine repo | `main` is still `74d36eed`. No rule code changed. |
| Lean toolchain | `lean-toolchain`, `toolchain/sources.lock` | `v4.35.0`, archive digest `6747b099…307b`. Unchanged. |
| Source repository | `gh api` compare of `29c82c2` with tax-sources `main` | `29c82c2` is 11 commits behind `main` (`b4fa3ac9`), not diverged. |
| Manifest file | `gh api` contents at `29c82c2` and at `main` | Same git blob `7d4b424…` at both. File SHA-256 `ff7e0fd8…00f0`. |
| Artifact digest | field `source.sha256` in the manifest | `e88d61d4…1938`, 5,649 bytes, edition 2024, current through 2025-01-06. |
| Native check | operator answer on feature-66902259b914 | Job `rj-1cb47245` passed on `74d36eed`. |

The GovInfo page itself was not re-hashed in this ticket. That stays a queue job (section 6).

**Corrections.** Section 6 told the reviewer to hash the manifest file and expect the artifact digest. Those are two
different values, so a careful reviewer would have reported a false mismatch. Section 6 now checks the file digest and
the digest fields one by one, and section 2 pins the manifest file digest. Section 6 no longer lists the queue command
as a risk. Section 1 names the § 63(c) scope and decision D-a43cb01d. Nothing else changed: callers, exclusions,
unresolved facts, the twelve fictional examples and the tracer in section 8 stand as written.

**Tracer filing.** On 2026-12-01 `yurei product roadmap add` refused a new item: "this review already filed 3 of 3
roadmap items". The agent did not work around that cap. The tracer stays idea-79daad35, which the operator already
named as engineering's next step (answer on orch-987b359c).

**Handoff (product to engineering, kind: spec).**

- **To engineering:** section 8 is the spec, as in section 9. Use the corrected section 6 commands from this branch.
- **To quality:** feature-145692700866 keeps sections 2, 4 and 7 as its boundary, plus the corrected section 6.
- **Ticket:** orch-2355050c. **Branch:** `yurei/orch-2355050c`, based on `yurei/orch-987b359c` (`54c4875`).
  **Build or gate:** none (one Markdown file, no engine code).
- **Open:** decision D-a43cb01d; the GovInfo re-hash; the effective period of the 2024 text (domain review). This file
  reaches `main` only through a pull request with code-owner review. The receipt commit `f027731` is not on `main` yet.

## 11. Re-verification and path to `main` for orch-b6ec5984 (2026-12-01)

Ticket orch-b6ec5984 is the fourth request for this scope. The agent kept § 7703(a) and wrote no new scope.
Earlier runs did not fail on content. Each one ended with the doc on a lane branch only. The handoff tool also
spooled instead of recording, so the verifier rejected each run with "no handoff recorded".

**Audit for decision dec-ca655274.** That open decision says four tickets closed "with no scope document in the repo"
and recommends an audit. Here is the audit result. The scope was written and pushed, but only to lane branches:

| Ticket | Branch, head | File |
| --- | --- | --- |
| orch-987b359c | `yurei/orch-987b359c`, `54c4875` | `docs/scope/first-cited-rule.md` (§ 7703(a)) |
| orch-2355050c | `yurei/orch-2355050c`, `9069020` | same file, sections 1 to 10 |
| orch-2d316d13 | `yurei/orch-2d316d13`, `7daf5b7` | `docs/scope/first-amended-rule-section-63c.md` (`historical-replay`) |
| orch-2ceb6451 | `yurei/orch-2ceb6451` | strategy note, names § 7703(a) as the start |

This branch, `yurei/orch-b6ec5984`, holds sections 1 to 11. Branches orch-987b359c and orch-2355050c are its
ancestors, so their commit ids stay valid. It also merges current `main` (`42f4b36`). Its diff against `main` is
this one file. The pull request named in the handoff below proposes it for `main`, with code-owner review.

**Pins re-checked on 2026-12-01.**

| Pin | How the agent checked it | Result |
| --- | --- | --- |
| Engine `main` | `git fetch origin`, `git diff 74d36eed origin/main` | `main` moved to `42f4b36`. Only `CLAUDE.md` and `.claude/skills/idle-stall/SKILL.md` changed. No rule, test, toolchain or lakefile change. |
| Engine pin for review | section 3 | Stays `74d36eed`, the revision job `rj-1cb47245` passed on. Rule and examples are byte-identical at `42f4b36`. |
| Lean toolchain | `lean-toolchain`, `toolchain/sources.lock` | `v4.35.0`, source commit `eb6cafb7…afc`, archive `6747b099…307b`. Unchanged. |
| tax-sources pin | `gh api` compare `29c82c2…main` | Status `ahead`, 11 commits. `main` is still `b4fa3ac9`. |
| Manifest file | `gh api` contents at `29c82c2` | SHA-256 `ff7e0fd8…00f0`, 872 bytes, blob `7d4b424…`. Same blob on tax-sources `main`. |
| Artifact digests | manifest fields | `sha256` `e88d61d4…1938`, `statute_html_sha256` `f900e8c0…51abe`, 5,649 bytes, edition 2024, current through 2025-01-06. |
| Effective period | manifest `applicability_review` | Still `pending`, both dates `null`. Remains **unknown** until domain review. |

The GovInfo page was not re-hashed. That stays a queue job (section 6). The receipt commit `f027731` is still off `main`.

**Acceptance criteria to sections.** (1) Rule, dated citation and edition: sections 1 and 2. (2) Source edition,
artifact digest, engine revision and Lean toolchain: sections 2, 3 and this section. (3) Callers, effective periods,
exclusions and unresolved facts: sections 2 and 4. (4) Twelve fictional examples, no private data: section 5.
(5) Smallest engineering step and the two separate quality records: sections 6, 7 and 8.

**Correction.** Sections 1 and 10 named decision D-a43cb01d. The decision store has no such id
(`yurei decisions -p craneq --all`, checked 2026-12-01). It was likely lost to the same store fault. The agent did not
raise it again. Choosing a different first rule is the `name-rule` option of the open decision dec-ca655274. Until
the operator picks that option, § 7703(a) stands as a reversible assumption.

**Tracer.** Engineering's next step stays idea-79daad35 (section 8), as the operator's answer on orch-2355050c says.
No second tracer is filed. The handoff-spool fault already has its own idea, idea-1d759ac3, so none is filed here.

**Handoff (product to engineering and quality, kind: spec).** Both were recorded in the store this time.

- **To engineering:** handoff `H-agent-2811133e-1a6`. Section 8 is the spec for idea-79daad35. Use the section 6 commands.
- **To quality:** handoff `H-agent-320fbe07-8f1`. feature-145692700866 uses sections 2, 4, 6 and 7. It records only `domainReview`.
- **Ticket:** orch-b6ec5984. **Branch:** `yurei/orch-b6ec5984`, pushed. **PR:** craneq-io/engine#14, open, not merged.
  **Build or gate:** none (one Markdown file). `release_submit` is not on this session's socket.
- **Open:** code-owner review of PR 14; the GovInfo re-hash; the effective period of the 2024 text (domain review);
  the operator's answer on dec-ca655274.

**Later check, same day (retry run).** tax-sources `main` moved to `2460b21`, 13 commits ahead of the pin. The two new
commits only add harness bundle 1.1.0. The manifest blob is still `7d4b424…` there, so every pin above stands. Sections
6 and 8 now use the gate command the repo `CLAUDE.md` names, `yurei build -- /bin/sh -c 'sh toolchain/native-check.sh'`.
The queue rejects some bare commands, and the receipt of `rj-1cb47245` does not record which form it ran.
The engineering handoff was confirmed again as `H-agent-32794a1d-1dd`.
