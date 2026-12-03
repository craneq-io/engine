# Domain review: 26 U.S.C. § 7703(a), 2024 edition

Status: **on hold. The review stopped at its first step because section 8 has not landed on `main`.**
The per-example verdicts this review owes (one for each section 8 example) are not given yet.
Written 2026-12-02 by a quality reviewer who did not write the rule, the scope or the examples.
This note covers legal scope only. It makes no compile claim.

**Native compiler reproduction is not part of this review and is still open.** The reviewer did not run
`toolchain/native-check.sh`, `lake` or `lean`. The `nativeCheck` record and this review stay separate, as section 7 of
the scope requires.

## 1. What was reviewed

| Item | Value |
| --- | --- |
| Scope doc | `docs/scope/first-cited-rule.md` on `main` at `2f72e6e` |
| Examples reviewed | None from section 8 (not landed). Preliminary notes on the section 5 table, E1 to E12 |
| Rule code read | `CraneQ/US/IRC/Section7703.lean` and `RuleScope.evaluate` in `CraneQ/Framework.lean`, on `main` |
| Statute text | GovInfo granule `USCODE-2024-title26-subtitleF-chap79-sec7703`, page "United States Code, 2024 Edition" |
| Source pin | `craneq-io/tax-sources` at `02fea4bcd27455446b9c1be853d52e18ad8dd860`, `manifests/usc/26/7703/2024.json` |

**Section 8 has not landed. The review stops here for the section 8 examples.** On `main` at `2f72e6e`,
section 8 is "Proposed engineering step" only. `CraneQTests.lean` on `main` holds `evaluate2024` examples for E4 and
E8 only. The section 8 work is in two commits on an unmerged lane branch:

- `85c9964` (test(7703): add evaluate2024 examples for every outcome), 63 lines in `CraneQTests.lean`;
- `fcea541` (docs(7703): record native gate for the evaluate2024 examples), the branch head. It rewrites section 8 of
  the scope doc and touches `coverage/rules.json`.

That branch is not on the remote and has no pull request (checked 2026-12-02). Its name carries an internal id, so it
is reported in the work tracker, not here. This review does not grade those examples as if they had landed.

The checks below cover only what is on `main`: the statute text, the scope doc and its section 5 table. They are
preliminary notes for the section 8 review. They do not replace it.

**Pin checks.**

- The manifest at the pinned revision hashed to `ff7e0fd8…00f0`, which matches section 2.
- It holds artifact `sha256` `e88d61d4…1938` and `statute_html_sha256` `f900e8c0…51abe`, also matching section 2.
- Re-hashing the GovInfo page itself was **not done**. The reviewer's queued fetch failed and printed nothing.
- The statute text below was read from the live GovInfo page. It is not tied to the pinned digest yet. This is an
  open item (finding R6).

## 2. Pinned statute text, § 7703(a)

> (a) General rule
> For purposes of part V of subchapter B of chapter 1 and those provisions of this title which refer to this
> subsection—
> (1) the determination of whether an individual is married shall be made as of the close of his taxable year;
> except that if his spouse dies during his taxable year such determination shall be made as of the time of such
> death; and
> (2) an individual legally separated from his spouse under a decree of divorce or of separate maintenance shall not
> be considered as married.

Source credit on the page: added Pub. L. 99-514, § 1301(j)(2)(A), Oct. 22, 1986. It was amended by Pub. L. 100-647
(1988) and Pub. L. 108-311 (2004). Both amendment notes change only subsection (b)(1).

## 3. Preliminary: section 5 table on `main` (not the section 8 review)

This table is not the per-example verdict the review owes. Section 8 replaces these rows with Lean examples. Each one
gets its own verdict once it lands.

Verdicts: **agree**, **disagree** (with reason) or **unclear** (with the open fact). Rows E8 to E12 test engine scope
and missing input. The statute does not decide them. They are checked against the scope doc's stated boundary instead.

| Id | Expected | Statute basis | Verdict |
| --- | --- | --- | --- |
| E1 | `⟨yearClose, married⟩` | (a)(1) first clause: determined at close of the year. No decree, so (a)(2) does not apply. | agree |
| E2 | `⟨yearClose, treatedAsUnmarried⟩` | (a)(1) year close; (a)(2): legally separated under a decree of separate maintenance, so not considered married. | agree. The word "final" is not in the statute. Whether an interlocutory or non-final decree counts is an open fact outside the pinned text (R4). |
| E3 | `⟨timeOfSpouseDeath, married⟩` | (a)(1) exception: spouse died during the year, so status is fixed at the time of death. Married then, no decree. | agree. The table's call column names an input `widowed`, which is not a `Relationship` value (R2). |
| E4 | `⟨timeOfSpouseDeath, treatedAsUnmarried⟩` | (a)(1) time of death; (a)(2) decree in force then. | agree |
| E5 | `⟨yearClose, married⟩` | (a)(1) exception covers only a death "during his taxable year". A death on 2025-01-10 is after a calendar 2024 year, so the general rule applies. | agree |
| E6 | `⟨yearClose, married⟩` | (a)(2) needs a decree. Living apart alone does not meet it. | agree for (a) only. § 7703(b) can treat some married people living apart as not married; it is excluded and needs its own rule (R5). |
| E7 | `⟨yearClose, treatedAsUnmarried⟩` | (a)(1): status at year close is not married. | agree in substance. The finding name merges "never married" with the (a)(2) decree route (R3). |
| E8 | `unresolved "spousal death timeline"` | (a)(1) cannot pick a time without knowing whether the spouse died during the year. | agree |
| E9 | `unresolved "relationship at the selected time"` | (a)(1) and (a)(2) both need the facts at the selected time. | agree |
| E10 | `outsideScope "taxable period"` | Engine scope is calendar 2024 only (section 2). Not a statute question. | agree (scope) |
| E11 | `outsideScope "jurisdiction"` | § 7703(a) is federal law; a state rule is out of scope. | agree (scope) |
| E12 | `unresolved "jurisdiction"` | Matches `RuleScope.evaluate` when the year is 2024 and jurisdiction is missing. | agree (scope) |

On the section 5 rows alone: 12 agree, 0 disagree, 0 unclear. Five rows carry notes, listed in section 5 below.
This count is not the section 8 verdict.

The section 4 open question "whether the year-close default needs a separate input for a death after the year ends"
is answered by E5: no. (a)(1) ignores a death after the year closes, so the caller classifies it as no death
during the year.

## 4. Scope checks

| Check | Result |
| --- | --- |
| Supported callers | Section 4 item 1 matches the lead-in of (a) word for word. Section 1 glosses part V of subchapter B of chapter 1 as "the individual income tax". That is wrong. Part V is "Deductions for personal exemptions" (§§ 151 to 153). Other provisions reach § 7703(a) only by referring to it (R1). |
| Effective period | The 2024 edition notes show no amendment to subsection (a) since it was added in 1986. The text quoted above therefore governs calendar 2024. The manifest still has `effective_from: null`. The page's effective-date note speaks of bonds issued after Aug. 15, 1986. The reviewer infers that this is about the 1986 renumbering, not the marital-status rule. The exact `effective_from` stays open (R7). |
| Edition | 2024 edition, current through 2025-01-06. This matches the manifest's `edition` and `current_through` fields. |
| Exclusions | All seven are real limits of (a) or of the engine. § 7703(b) is correctly excluded. No exclusion removes something (a) requires. |
| Unresolved facts | Section 4 lists four cases. The code has two more. Both jurisdiction and period missing returns `unresolved "jurisdiction and taxable period"`. A missing jurisdiction with a year other than 2024 returns `outsideScope "taxable period"`. Neither case is in the table (R8). |
| Rule code | `assessmentTime` follows (a)(1). `assess` applies (a)(2) only to the facts at the selected time. Both match the statute. |

## 5. Findings

| Id | Kind | Finding | Suggested fix |
| --- | --- | --- | --- |
| R1 | gap | Section 1 calls part V of subchapter B of chapter 1 "the individual income tax". It is "Deductions for personal exemptions". | Replace the gloss with the part's title, or drop it. |
| R2 | gap | The E3 call column says `widowed`, which is not a `Relationship` value. The intended input gives different facts at each time: married at death, unmarried at year close. | State the call as a function of the time, as commit `85c9964` does. |
| R3 | note | `treatedAsUnmarried` covers both "not married" under (a)(1) and "not considered married" under (a)(2). The statute treats them alike for (a), so no outcome changes. | Keep. Revisit if a caller needs the route. |
| R4 | open fact | Whether a non-final (interlocutory) decree counts under (a)(2). The pinned text does not say. It may sit in regulations, which are not pinned. | Add to the open questions; pin a regulation source if it is in scope. |
| R5 | boundary | E6's result is correct for (a) alone. Under § 7703(b) the same person could be treated as not married. | Note in E6 that § 7703(b) is not applied. |
| R6 | open | The reviewer did not re-hash the GovInfo page against `e88d61d4…1938`. The queued fetch failed. | Re-hash through the queue and record the match or mismatch. |
| R7 | open fact | `effective_from` in the manifest is still null. | The source owner sets it after checking Pub. L. 99-514 § 1301 and the prior § 143(a). Do not edit the pin in this repo. |
| R8 | gap | The section 4 unresolved table omits the "jurisdiction and taxable period" and "missing jurisdiction, wrong year" cases. | Add both rows. |

None of the findings changes an expected outcome.

## 6. Fictional data and privacy

Every example uses an invented filer label (Filer A to Filer I), invented dates and a placeholder state code
`US-XX`. No example holds a name, an identifier, an address, an amount or a real return. All twelve section 5 rows pass. None is flagged.
The section 8 examples still need this check once they land.

## 7. Record status

`coverage/rules.json` keeps `domainReview.status: pending` for now. Two things must happen before it moves:

- the section 8 examples land;
- R6 (the re-hash of the GovInfo page) is closed.

The native check remains a separate record and is not touched by this review.

## 8. What is left

1. The section 8 lane branch is pushed, reviewed and merged to `main`.
2. A reviewer grades each section 8 example against § 7703(a), citing subsection and paragraph: agree, disagree or
   unclear. The same reviewer checks each one is fictional.
3. R6 is closed.

Until then this review stays on hold. Native compiler reproduction is still open and is not part of this review.
