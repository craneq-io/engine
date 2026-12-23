# First cited federal rule: 26 U.S.C. § 7703(a), 2024 edition

Scope for review. All pins were checked on 2026-12-01.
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
| Source repository pin | `craneq-io/tax-sources` at `02fea4bcd27455446b9c1be853d52e18ad8dd860`, file `manifests/usc/26/7703/2024.json` |
| Manifest file SHA-256 | `ff7e0fd8767c55036b4694bae427c004cebf449821fa3e7303b8f49fe1b000f0` (872 bytes, git blob `7d4b42430a3f87bd020a3e0d6a95763e46e82710`) |
| Engine coverage period | Calendar taxable year 2024 only (`TaxPeriod.calendarYear 2024`). This is an implementation choice. |
| Legal effective period of the text | **Unknown.** The manifest records `applicability_review.status: pending`, `effective_from: null`, `effective_until: null`. The domain review settles it. |

The source pin was checked on 2026-12-01: `02fea4b` is an ancestor of tax-sources `main` (11 commits behind it), and the
manifest at that revision holds the digests above. Fiscal years, and any year other than calendar 2024, are out of scope.

## 3. Engine and toolchain pins

| Pin | Value |
| --- | --- |
| Engine repository | `https://github.com/craneq-io/engine.git` |
| Engine revision | `85c9964440a2f5ead17ef3eb76a2a6fbbb8c704e` (§ 7703(a) examples). Rule code last changed at `05ce64b`. |
| Lean toolchain | `leanprover/lean4:v4.35.0` (`lean-toolchain`), source commit `eb6cafb7290e8bd5f2937522d8d804f58f02bafc` |
| Lean source archive SHA-256 | `6747b099d03d3675f2716e7cf5924a16bfbf75822b13a3d36f51f933ffcc307b` (`toolchain/sources.lock`) |
| Dependencies for building Lean from source | CMake 3.31.9, pkgconf 2.5.1, OpenSSL 3.5.5, libuv 1.52.1, each pinned by SHA-256 in `toolchain/sources.lock` |
| External Lean packages | None (`lakefile.toml`) |

Use the engine revision in the table to reproduce the examples. For a source build of Lean,
verify each archive against `toolchain/sources.lock`. Applying `toolchain/no-optional-tools.patch`
to Lean enables the CMake option `-DBUILD_AUXILIARY_TOOLS=OFF` to skip CaDiCaL and leantar.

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
The "Today" column shows where each example lives at engine `85c9964`. Rows marked *to add* were added by the engineering step in section 8.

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

## 6. Reproducing the build and checking sources

To reproduce the examples at the historical revision in section 3, start with a clean checkout
of that revision and put Lean 4.35.0 and its matching Lake on `PATH`. From the engine root, run

```sh
lake build
perl toolchain/check-coverage.pl
```

For the full checks on a revision that includes [check.sh](../../check.sh), run `sh check.sh`
from the engine root. It runs both commands above and then `sh toolchain/check-source-refs.sh`.
The last step uses Git to fetch the pinned tax-sources revisions and checks the manifest references
and README links. See the [build prerequisites](../../README.md#build-and-check).
Record the exact engine revision, toolchain version and result for each reproduction.
For `CraneQ.US.IRC.Section7703.evaluate2024`, a rerun must use engine revision
`85c9964440a2f5ead17ef3eb76a2a6fbbb8c704e`, the revision `nativeCheck` records for it.
A reproduction counts only at that revision.
An independent rerun is recorded in `coverage/rules.json`, entry `Section7703.evaluate2024`, field `reproduction`.

For an independent check of the source pin, use the GitHub CLI to read the manifest at its
pinned revision. Compare the manifest file's digest and the two fields below with section 2.

```sh
M='repos/craneq-io/tax-sources/contents/manifests/usc/26/7703/2024.json?ref=02fea4bcd27455446b9c1be853d52e18ad8dd860'
gh api "$M" --jq .content | base64 -d | shasum -a 256          # must print ff7e0fd8…00f0
gh api "$M" --jq .content | base64 -d | grep '"sha256"'        # must show e88d61d4…1938
gh api "$M" --jq .content | base64 -d | grep statute_html      # must show f900e8c0…51abe
```

To verify the artifact itself, compare the SHA-256 of the downloaded GovInfo page with the artifact
digest in section 2. GovInfo may republish the page. Record any mismatch and retain the original pin.

The earlier build at `c696b7998ef5d53d42fcc35994a89848508fb2e6` passed with the Lean source
revision in section 3. That result applies only to that earlier engine revision.

## 7. Three separate records

| Record | Who writes it | Where | What it may claim |
| --- | --- | --- | --- |
| Build result | Maintainer who verified the build | `coverage/rules.json`, entry `Section7703.evaluate2024`, field `nativeCheck` (`status`, `engineRevision`) | The pinned revision compiled and every example holds. Nothing about legal correctness. |
| Domain review | A reviewer who did not write the rule | Same entry, field `domainReview` (`status`, `reviewer`, `date`), plus a committed review note | Legal scope, branch-by-branch match to the cited text, effective period. No compile result. |
| Reproduction | Maintainer who reruns the build independently | Same entry, field `reproduction` (`status`, `engineRevision`, `role`, `date`) | Pending until an independent rerun is recorded. Afterwards, the same engine revision compiled again. Nothing about legal correctness. |

A passing build leaves the domain review unchanged. An independent rerun is recorded in the
`reproduction` field of the same entry. All three records must cover the same engine
revision before the review is complete.

## 8. Proposed engineering step

Title: **§ 7703(a) 2024: entry-point examples for every outcome, pinned in the scope doc.**

- Add E1 to E3, E5, E6, E7 and E9 to E12 from section 5 as `evaluate2024` examples in `CraneQTests.lean`. Keep the
  existing `assess` examples.
- Change no rule code. If a new example fails, stop and file the finding; do not change the rule to fit.
- After merge, update section 3 with the merge commit.
- Run `sh check.sh` on the revision under review. Record the build result in `nativeCheck`
  and leave `domainReview` untouched.
- Out of scope: § 7703(b), other entry points, and any domain judgment.
