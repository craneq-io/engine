# First cited federal rule: 26 U.S.C. § 7703(a), 2024 edition

Status: scope for review (theme `cited-rule`). Written 2026-12-01 by the product department; every pin was
re-checked the same day.
This file changes no engine code. It fixes what a second reviewer reproduces and what stays out of scope.

## 1. Choice

The first cited rule is **§ 7703(a), determination of marital status**, through the entry point
`CraneQ.US.IRC.Section7703.evaluate2024`.

Why this rule and not another entry point already on `main`:

| Candidate | Sources to pin | Reason it is not first |
| --- | --- | --- |
| **§ 7703(a)** `evaluate2024` | 1 GovInfo granule | Chosen. One artifact, no inflation table, no money units. The roadmap names it as the start. Its domain review is already planned for the next release. |
| § 63(c) `basic2024`, `standard2024` | Code text plus Rev. Proc. 2023-34 | Needs two artifacts and an IRS inflation table. Pub. L. 119-21 amends § 63(c) for years after 2024, so it fits the `historical-replay` theme better. |
| § 1001(a) `realized2024` | 1 granule | Applies to all taxpayers, not only individuals. Composes with `PropertyBasis`, which has five more sources. |
| `PropertyBasis`, `Form8949` | 5 to 6 sources | Broadest source set. Form 8949 is a reporting worksheet, not a rule of the Code. |

A separate scope proposal picks § 63(c) because it has an enacted amendment. That test belongs to the
`historical-replay` theme and is planned there. For the `cited-rule` theme the first rule stays § 7703(a). The choice
is reversible: work proceeds with § 7703(a) unless the project owner names another rule.

§ 7703(a) sits in subtitle F, but it states its own reach: part V of subchapter B of chapter 1 (deductions for
personal exemptions, §§ 151 to 153) and provisions that refer to subsection (a). The engine models only that reach.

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
| Engine revision | `85e524343afbbeb37d0ee91aaf3e0cdc39e4ff21` (the § 7703(a) examples commit, native-gated). Rule code last changed at `a63936f`. The merge commit of that PR replaces this pin in a follow-up change, because a PR cannot name its own merge commit. |
| Lean toolchain | `leanprover/lean4:v4.35.0` (`lean-toolchain`), source commit `eb6cafb7290e8bd5f2937522d8d804f58f02bafc` |
| Lean source archive SHA-256 | `6747b099d03d3675f2716e7cf5924a16bfbf75822b13a3d36f51f933ffcc307b` (`toolchain/sources.lock`) |
| Build dependencies | CMake 3.31.9, pkgconf 2.5.1, OpenSSL 3.5.5, libuv 1.52.1, each pinned by SHA-256 in `toolchain/sources.lock` |
| External Lean packages | None (`lakefile.toml`) |

The engineering step in section 8 pins the revision its native gate ran on. Its merge commit is written here in a
follow-up change after landing, since the merge commit does not exist inside the PR. A reviewer always reproduces the
revision written here, never a moving branch.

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
| Jurisdiction and taxable period | `unresolved "jurisdiction and taxable period"` |
| Jurisdiction, with a taxable year other than 2024 | `outsideScope "taxable period"` |
| Whether the spouse died during the year | `unresolved "spousal death timeline"` |
| Relationship at the selected time | `unresolved "relationship at the selected time"` |

**Open questions for domain review:** the effective period of the 2024 text for calendar 2024;
whether "married without a qualifying decree" and "unmarried" are the only classes a reviewer needs at the selected time;
whether the year-close default needs a separate input for a death after the year ends.

## 5. Fictional examples

All people and dates are invented. No example uses a real return, person or identifier.
The "Today" column shows where each example lives at engine `85e5243`. Rows marked *to add* were added by the engineering step in section 8.

| Id | Fictional facts | Call | Expected | Today |
| --- | --- | --- | --- | --- |
| E1 | Filer A, married all of 2024, no decree, spouse alive | `evaluate2024`, no death, married w/o decree | `determined ⟨yearClose, married⟩` | `assess`, `evaluate2024` |
| E2 | Filer B, final separate-maintenance decree in force on 2024-12-31 | no death, separated under decree | `determined ⟨yearClose, treatedAsUnmarried⟩` | `assess`, `evaluate2024` |
| E3 | Filer C, spouse died 2024-10-15, married at death, unmarried at year end | death in year; `married` at the death, unmarried at year close | `determined ⟨timeOfSpouseDeath, married⟩` | `assess`, `evaluate2024` |
| E4 | Filer D, spouse died in 2024 while separated under decree | death in year, separated under decree | `determined ⟨timeOfSpouseDeath, treatedAsUnmarried⟩` | `evaluate2024` |
| E5 | Filer E, spouse died 2025-01-10, after the year closed | no death in year, married w/o decree | `determined ⟨yearClose, married⟩` | `evaluate2024` |
| E6 | Filer F, moved out in March 2024, no decree | no death, married w/o decree | `determined ⟨yearClose, married⟩` | `assess`, `evaluate2024` (comment) |
| E7 | Filer G, never married | no death, unmarried | `determined ⟨yearClose, treatedAsUnmarried⟩` | `assess`, `evaluate2024` |
| E8 | Filer H, death timeline not yet established | death unresolved | `unresolved "spousal death timeline"` | `evaluate2024` |
| E9 | Filer I, no spouse death, relationship evidence missing | no death, relationship unresolved | `unresolved "relationship at the selected time"` | `evaluate2024` |
| E10 | Filer A's facts, calendar 2025 | federal 2025 | `outsideScope "taxable period"` | `evaluate2024` |
| E11 | Filer A's facts, a state jurisdiction | `other "US-XX"`, 2024 | `outsideScope "jurisdiction"` | `evaluate2024` |
| E12 | Filer A's facts, no jurisdiction given | none, 2024 | `unresolved "jurisdiction"` | `evaluate2024` |

Each example is a Lean `example ... := rfl` in `CraneQTests.lean`, so a wrong result fails the build.

## 6. The native check a reviewer runs

The reviewer runs the same check the engine author ran, at the pins above, through the build queue only.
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

A queue job ran this native check on `74d36eed` and printed "Build completed successfully (11 jobs)" and the
receipt line above, exit 0. `coverage/rules.json` on `main` records that result as `nativeCheck: passed` for this
revision. A planned citation check adds a SourceRef-to-manifest step to this script; it is not on `main` yet.

## 7. Two separate records

| Record | Who writes it | Where | What it may claim |
| --- | --- | --- | --- |
| Native check | Engineering or release, from the queue receipt | `coverage/rules.json`, entry `Section7703.evaluate2024`, field `nativeCheck` (`status`, `engineRevision`) | The pinned revision compiled and every example holds. Nothing about legal correctness. |
| Domain review | Quality, a reviewer who did not write the rule | Same entry, field `domainReview` (`status`, `reviewer`, `date`), plus a committed review note | Legal scope, branch-by-branch match to the cited text, effective period. No compile result. |

A pass in one record never sets or implies the other. A reviewer who reruns the native check writes a second receipt;
that is still a native result. The theme counts the rule as done only when both records hold for the same engine revision.

## 8. Proposed engineering step

Title: **§ 7703(a) 2024: entry-point examples for every outcome, pinned in the scope doc.**

- Add E1 to E3, E5, E6, E7 and E9 to E12 from section 5 as `evaluate2024` examples in `CraneQTests.lean`. Keep the
  existing `assess` examples.
- Change no rule code. If a new example fails, stop and file the finding; do not change the rule to fit.
- Update section 3 of this file with the merge commit, in the same PR.
- Gate through the build queue (`yurei build -- /bin/sh -c 'sh toolchain/native-check.sh'`). Record the receipt only in
  the coverage record; leave `domainReview` untouched.
- Out of scope: § 7703(b), other entry points, and any domain judgment.
