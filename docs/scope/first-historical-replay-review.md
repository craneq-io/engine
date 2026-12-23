# Source check: first historical replay scope (26 U.S.C. § 63(c))

Checked on 2026-12-03: the first draft of [first-historical-replay.md](first-historical-replay.md) (git blob
`8b54e0581b0d1e18b8825c937b7085b321779832`), proposed in
[#44](https://github.com/craneq-io/engine/pull/44). Section numbers, quotes and "`main`" below refer to that draft and
that date. Part 4 records what changed since.

This is an automated comparison of the draft with its pinned sources. It is not a review by a tax professional, and
`domainReview` in `coverage/rules.json` stays `pending`. No build was run, and nothing here is a compiler result.

Verdict: **accept with changes.** Every pinned digest matches, and every figure and citation in sections 2 and 3
matches the pinned bytes. Two medium findings (R2, R3) should be fixed in the scope before engineering starts.

## 1. Re-hash of the pinned sources (done first)

Manifest: fetched `evidence/26-usc-63/sources.json` from `craneq-io/tax-sources` at
`c37cc9270c935e05cbebc6d57b14600f770c652a`.

| Item | Doc value | Re-hash result |
| --- | --- | --- |
| Manifest size | 2,551 bytes | 2,551, match |
| Manifest git blob | `ce178097dead2d09d9cbff9fabfa2212050025a8` | match |
| Manifest SHA-256 | `f490959f…fdea` | `f490959f716375b9664ff7bbffd12f03a53a11e0e1721a27861895b6ed8fdfea`, match |
| `README.md` git blob, pin and `main` | same at both | `fe414cf0…` at both, match |
| `c37cc92` vs tax-sources `main` | ancestor, 14 behind | compare API: `main` ahead by 14, behind by 0, match |

Artifacts: each URL in the manifest was fetched from its publisher on 2026-12-03 (HTTP 200 for all six). Bytes and
SHA-256 were compared with the manifest and with section 6 of the scope. The fetch is data only; nothing was built.

| Artifact | Bytes (doc / fetched) | SHA-256 |
| --- | --- | --- |
| `usc-2024.htm` | 42,180 / 42,180 | match `1f095b81…e470d` |
| `enactment.htm` | 1,217,741 / 1,217,741 | match `84000b07…9004d` |
| `olrc-119-120.htm` | 52,561 / 52,561 | match `088f0199…3f085` |
| `rp-23-34.pdf` | 255,987 / 255,987 | match `544ba41c…aae57` |
| `rp-24-40.pdf` | 249,076 / 249,076 | match `4de9db6b…2af1f` |
| `rp-25-32.pdf` | 260,406 / 260,406 | match `e9ada115…4635b` |

All six digests match the doc. The open question "the six artifact digests are not yet re-hashed" is closed.

## 2. Findings

Severity: **medium** must be fixed before engineering builds on the scope; **low** should be fixed in the same
change; **info** needs no change; **pass** records a check that held.

| Id | Section | Severity | Finding |
| --- | --- | --- | --- |
| R1 | 6 | pass | Manifest and all six artifacts re-hash to the pinned sizes and SHA-256 digests (part 1). |
| R2 | 6 | medium | The engine-revision row says `coverage/rules.json` "records `nativeCheck: passed` for `basic2024` here". At `c696b79` the record is `pending` with no engine revision. The `passed` record naming `c696b79` was added later on `main` (commit `bea1d1c`). Reword: "a later commit on `main` records `nativeCheck: passed` for this revision". |
| R3 | header | medium | "Engineering starts after the first cited rule, § 7703(a), has landed" is ambiguous. `Section7703.evaluate2024` is on `main` with `nativeCheck: passed` and `domainReview: pending`. Say which one engineering waits for. The replay does not call § 7703 (section 4 leaves it to the caller), so "landed on `main`" is enough and is already true. |
| R4 | 2 | pass | Earlier text: `usc-2024.htm` has the heading "Special rules for taxable years 2018 through 2025", the reach "after December 31, 2017, and before January 1, 2026", "$12,000" for (A)(ii), and the credit "Pub. L. 115–97 … 11021(a), Dec. 22, 2017, … 131 Stat. … 2072". § 63(g) reads as quoted. |
| R5 | 2 | pass | Amendment: `enactment.htm` § 70102 starts on 139 Stat. 158 and runs onto 159. (a) strikes the 2026 end date and changes the heading to "Beginning After 2017". (b)(2) puts "$15,750" in place of "$12,000". (b)(3) and (4) move the inflation years to 2025 and 2024. (c) applies to taxable years beginning after December 31, 2024. `olrc-119-120.htm` shows the amended text, the same notes and "current through Public Law 119-120 (October 7, 2026)". |
| R6 | 2 | low | "Current through 2025-01-06" for the 2024 edition is not in the pinned page. The page says only "United States Code, 2024 Edition". The date comes from the manifest's citation field. Say so in the table. |
| R7 | 2, 5 | low | The OLRC release carries a later law that amends § 63 itself: Pub. L. 119-108 § 2(c) (Sept. 11, 2026) added § 63(b)(8), effective for taxable years beginning after 2024-12-31. It does not touch § 63(c). The OLRC notes list no other change to (c)(2) or (c)(7) after 2017 than § 70102. This answers open question 2: yes, for § 63(c)(7). Add § 63(b) to the exclusions, and name Pub. L. 119-108 in the note that the release carries other laws. |
| R8 | 3 | pass | 2024: `rp-23-34.pdf` section 3 is "2024 Adjusted Items"; § 3.15(1) gives $14,600 for unmarried individuals and for married filing separately. |
| R9 | 3 | pass | Superseded 2025 figure: `rp-24-40.pdf` puts the adjusted items in section 2 ("2025 Adjusted Items"), so § 2.15(1) is the right cite even though Rev. Proc. 2023-34 uses section 3. It gives $15,000. |
| R10 | 3 | pass | 2025 and 2026: `rp-25-32.pdf` § 3.01 gives $15,750 and states "section 2.15(1) of Rev. Proc. 2024-40 is removed". § 4.14(1) gives $16,100 for 2026. The arithmetic holds: $1,150 total, $400 inflation step, $750 amendment. |
| R11 | 3, 5 | low | Open question 1: the amended § 63(c)(7)(A)(ii) sets $15,750 for 2025 directly, because the inflation step in (B)(ii) starts only after 2025. So the statute is the operative source and Rev. Proc. 2025-32 § 3.01 confirms it. Section 8 already names `enactment.htm` as primary; make the section 3 "Source of the figure" column match. $15,000 has no 2025 use. |
| R12 | 5 | low | "The pinned inventory tabulates only the 'other' figure" is true of the tax-sources README, but `rp-25-32.pdf` § 3.01 also gives $31,500 (joint, surviving spouse) and $23,625 (head of household). Excluding those categories is a scope choice. Say that, so a later scope knows the figures are already pinned. |
| R13 | 3, 4 | info | The § 63(c)(2)(C) "other" category also covers married filing separately (same $14,600 and $15,750 in the Rev. Procs.). Filer K is never married, so the examples are right. Callers should not read "other" as "unmarried". |
| R14 | 5 | info | Open question 3 (a GovInfo 2025 edition) cannot be answered from the pins. Open question 4 (pin Pub. L. 115-97): the 2024 edition's credit and notes carry the citation, so no change is needed for this replay. |
| R15 | 6, 9 | pass | `lean-toolchain` is `leanprover/lean4:v4.35.0`. `toolchain/sources.lock` has the stated Lean archive hash and the four dependencies. `Section63.lean`, `Framework.lean`, `lean-toolchain` and `sources.lock` show no diff from `c696b79` to `b5bb03b`. The result strings in section 5 match the code: jurisdiction and taxable period in `Framework.lean`, eligibility and category in `Section63.lean`. |

## 3. Not checked

- Section 7 reproduction (native runs at both revisions): out of scope for this check.
- Section 4 callers were checked only against the statute and the existing result strings, not by running anything.

## 4. Follow-up, 2026-12-23

The scope now includes the changes for R2, R3, R6, R7, R11, R12 and R13. R14's first question, whether a GovInfo 2025
edition exists, stays open in section 5 of the scope.

The manifest and all six artifacts were fetched and hashed again on 2026-12-23. Every size and digest still matches.
R15's "no diff" holds only up to `b5bb03b`: commit `75ae572` later changed the amount type in `Framework.lean` and
`Section63.lean` from `Nat` to `Dollars`. The result strings and figures are unchanged.
