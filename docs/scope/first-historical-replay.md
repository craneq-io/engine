# First historical replay: 26 U.S.C. § 63(c), calendar 2024 and 2025

Status: scope for review (theme `historical-replay`). Written 2026-12-03 by the product department; every pin was
checked the same day. This file changes no engine code and runs no native check.
Engineering starts after the first cited rule, § 7703(a) in [first-cited-rule.md](first-cited-rule.md), has landed.

## 1. Choice

The amendment is **Pub. L. 119-21, § 70102**, enacted 2025-07-04. It amended § 63(c)(7), which sets the basic
standard deduction. The replay covers one amount: the § 63(c)(2)(C) "other" category, entry point
`CraneQ.US.IRC.Section63.basic2024` (on `main`) and a new `Section63.basic2025`.

Why this amendment:

- **§ 7703 feeds this rule.** § 63(g) reads: "For purposes of this section, marital status shall be determined under
  section 7703." The engine's first cited rule is § 7703(a).
- **Both periods are already pinned.** `craneq-io/tax-sources` holds the pre-amendment Code, the enacted law, the
  post-amendment Code and the IRS figures for both years, at the revision the engine already cites.
- **The earlier result already exists.** `basic2024` returns $14,600 for this category, and a native check passed on it.
- **One whole-dollar amount.** No money arithmetic, no new Framework type.

| Candidate | Enacted amendment pinned in tax-sources? | Outcome |
| --- | --- | --- |
| **§ 63(c)(2), (7)** | Yes: `evidence/26-usc-63/` (six artifacts, both periods) | Chosen |
| § 7703(a) | No. The 2023 and 2024 manifests carry the same `statute_html_sha256` (`f900e8c0…51abe`) | Stays the first cited rule; nothing to replay |
| § 1001, § 1011 to § 1016, § 1031, § 1091, § 1211 to § 1223 | No. Only 2024 manifests exist | Not a replay candidate yet |

## 2. The amendment

| | Earlier period | Later period |
| --- | --- | --- |
| Text in force | § 63(c)(7) as added by the 2017 law, heading "Special rules for taxable years 2018 through 2025" | § 63(c)(7) as amended, heading "Special rules for taxable years beginning after 2017" |
| Enactment citation | Pub. L. 115-97, title I, § 11021(a), Dec. 22, 2017, 131 Stat. 2072 | Pub. L. 119-21, title VII, § 70102(a) to (c), July 4, 2025, 139 Stat. 158 to 159 |
| Reach | Taxable years beginning after 2017-12-31 and before 2026-01-01 | Taxable years beginning after 2024-12-31 (§ 70102(c)) |
| Statutory amount, (c)(7)(A)(ii) | $12,000, adjusted for inflation each year | $15,750, adjusted for inflation for years after 2025 |
| Source edition | U.S. Code, 2024 edition, current through 2025-01-06 (GovInfo) | OLRC release through Pub. L. 119-120, 2026-10-07, read with the enacted law |

OLRC is the Office of the Law Revision Counsel. Its later release also carries unrelated laws, so each change is
attributed to the enacted law, never to the release.

What § 70102 changed, per the amendment notes: (a) removed the 2026 end date; (b) raised the amounts, with
$15,750 in place of $12,000 for this category, and moved the inflation base so adjustment starts after 2025; (c)
applied both to taxable years beginning after 2024-12-31. A calendar year that began 2025-01-01 falls under the amendment, though the law was enacted in July.

How this was checked: the citations and reach come from the tax-sources inventory at the pin in section 6. The
product department also read the 2024 GovInfo page (§ 63(g), the 2017 source credit and note) and the live OLRC
page (the 2025 notes and the § 70102(c) effective-date note) on 2026-12-03. That reading is not a re-hash of the
pinned bytes. The domain reviewer confirms each line against the pinned artifacts.

## 3. Two effective periods and one fictional case

**Filer K** (fictional): never married, so § 7703(a) treats K as unmarried (compare example E7 of the first cited
rule). K is not a surviving spouse or head of household, cannot be claimed as a dependent and does not itemize.
The facts are the same in both years.

| Period | Call | Expected | Source of the figure |
| --- | --- | --- | --- |
| Calendar 2024 (earlier) | `basic2024 (federal 2024) (some .ordinary) (some .other)` | `determined 14600` | Rev. Proc. 2023-34 § 3.15(1) |
| Calendar 2025 (later) | `basic2025 (federal 2025) (some .ordinary) (some .other)` | `determined 15750` | § 63(c)(7)(A)(ii) as amended; Rev. Proc. 2025-32 § 3.01 |

The two results differ by $1,150. Per the pinned inventory, the earlier text would have given $15,000 for 2025
(Rev. Proc. 2024-40 § 2.15(1)). So $400 of the change is the earlier text's own inflation step, and $750 is the
amendment. Rev. Proc. 2025-32 § 3.01 removed the $15,000 figure; the engine must never return it.

**What "replay" means here.**

1. At the earlier engine revision (section 6), the 2024 call returns `determined 14600`. That is the recorded
   earlier result.
2. At the earlier revision, a 2025 call to `basic2024` returns `outsideScope "taxable period"`. The pre-amendment
   engine refuses a later year; it never guesses.
3. At the later engine revision, both rows of the table hold in the same build.
4. At the later revision, the 2025 call never returns `determined 15000`.

## 4. Supported callers

A caller that has already established all of these:

1. Jurisdiction is US federal, and the taxable period is calendar 2024 or calendar 2025.
2. The case is ordinary (`DeductionCase.ordinary`): no § 63(c)(5) dependent limit, no § 63(c)(6) bar, no election.
3. The § 63(c)(2) category is "other": no joint return, not a surviving spouse, not a head of household. Under
   § 63(g) the marital status behind that category comes from § 7703. For 2024 a caller may use
   `Section7703.evaluate2024`; a marital finding alone still does not set the category. The engine has no § 7703
   entry point for 2025, so the caller establishes 2025 marital status itself.

**Result.** The basic standard deduction in whole dollars, or `unresolved` naming the missing fact, or
`outsideScope` naming the boundary. The caller picks the entry point for the period; the engine does not select it.

## 5. Exclusions and unresolved facts

**Exclusions** (each needs its own scope and review):

- 2025 amounts for joint returns, surviving spouses and heads of household. The pinned inventory tabulates only the
  "other" figure. `basic2025` returns `outsideScope "deduction category"` for them.
- § 63(c)(3) additional amounts (no `standard2025`), § 63(c)(5) and (6), and itemizing.
- 2026 and later ($16,100 for 2026 per Rev. Proc. 2025-32 § 4.14(1)), fiscal years, and any other period.
- Choosing the period inside the Framework, and composing § 7703 with § 63 inside the engine.
- Any legal conclusion about a real taxpayer.

**Unresolved inputs** return a result instead of a guess, exactly as `basic2024` does today:

| Missing input | Result |
| --- | --- |
| Jurisdiction | `unresolved "jurisdiction"` |
| Taxable period | `unresolved "taxable period"` |
| Ordinary eligibility | `unresolved "ordinary deduction eligibility"` |
| Category | `unresolved "deduction category"` |

**Open questions for the domain review:**

- Is Rev. Proc. 2025-32 § 3.01 the operative 2025 figure for this category, with no remaining use for $15,000?
- Does the OLRC release match § 70102 for § 63(c)(7) alone, given it carries later laws?
- Does a GovInfo 2025 Code edition exist to replace the OLRC page as the later Code source? Unknown.
- The pre-amendment law has no pinned enactment artifact. Pub. L. 115-97 is cited through the 2024 edition's
  notes only. Whether to pin it is open.
- The six artifact digests come from the inventory and are not yet re-hashed (section 7).
- Where the replay receipt is stored (a coverage field or a review note) is not decided.

## 6. Pins to record

Source repository: `craneq-io/tax-sources` at **`c37cc9270c935e05cbebc6d57b14600f770c652a`**, manifest
`evidence/26-usc-63/sources.json` (2,551 bytes, git blob `ce178097dead2d09d9cbff9fabfa2212050025a8`, SHA-256
`f490959f716375b9664ff7bbffd12f03a53a11e0e1721a27861895b6ed8fdfea`). Checked 2026-12-03: `c37cc92` is an ancestor of tax-sources
`main` (14 commits behind), and the manifest and `README.md` have the same git blobs at both revisions.
Inventory fields: `retrieved_on` 2026-11-25, `enacted_on` 2025-07-04, `applies_to_taxable_years_beginning_after`
2024-12-31.

| Pin | Earlier period (2024) | Later period (2025) |
| --- | --- | --- |
| Code edition artifact | `usc-2024.htm`, 42,180 bytes, `1f095b810947b437cbac8e1e2b2321a8257697a377645a837f036d69eb1e470d` | `olrc-119-120.htm`, 52,561 bytes, `088f0199f4db81a858ac2eb7d0f1b5ffc6c26a17b72b98e46a09379105a3f085` |
| Enacted law artifact | none pinned (see section 5) | `enactment.htm`, 1,217,741 bytes, `84000b07c382db50ead04ce65b70983e2dcd699a931d80cd3d2edac584e9004d` |
| IRS annual figure | `rp-23-34.pdf`, 255,987 bytes, `544ba41c7ba64f77da521e0d174a7b7394dc72b5c7c73d10adb19952d5aaae57` | `rp-25-32.pdf`, 260,406 bytes, `e9ada115fb43a4af5ea326ca91edd40ab0bf29b9be01d2c13d7b8fa96214635b` |
| Superseded figure (negative check only) | none | `rp-24-40.pdf`, 249,076 bytes, `4de9db6b6662b5c305a59100a027051628823b42fd5817ea4e383ad4c302af1f` |
| Engine revision | `c696b7998ef5d53d42fcc35994a89848508fb2e6`; `coverage/rules.json` records `nativeCheck: passed` for `basic2024` here | Unknown until the section 8 change merges; record its merge commit here in a follow-up change |
| Lean toolchain | `leanprover/lean4:v4.35.0`, source commit `eb6cafb7290e8bd5f2937522d8d804f58f02bafc`, archive `6747b099d03d3675f2716e7cf5924a16bfbf75822b13a3d36f51f933ffcc307b` | Whatever `lean-toolchain` and `toolchain/sources.lock` say at the later revision; today the same |
| Build dependencies | CMake 3.31.9, pkgconf 2.5.1, OpenSSL 3.5.5, libuv 1.52.1, by SHA-256 in `toolchain/sources.lock` | Same file at the later revision |

`Section63.lean`, `Framework.lean`, `lean-toolchain` and `toolchain/sources.lock` are unchanged from `c696b79` to the
`main` this file was written on (`b5bb03b`). A reviewer always reproduces a revision written here, never a branch.

## 7. How a reviewer reproduces the replay

Through the build queue only. Nothing is installed on the host, and no hosted CI is used.

```sh
git clone https://github.com/craneq-io/engine.git && cd engine
git checkout --detach c696b7998ef5d53d42fcc35994a89848508fb2e6    # earlier revision
sh toolchain/native-check.sh
git checkout --detach <later revision from section 6>
sh toolchain/native-check.sh
M='repos/craneq-io/tax-sources/contents/evidence/26-usc-63/sources.json?ref=c37cc9270c935e05cbebc6d57b14600f770c652a'
gh api "$M" --jq .content | base64 -d | shasum -a 256   # must print f490959f…fdea
```

Each run uses the script at its own revision. The artifact re-hash runs as a queue job with the loop in
tax-sources `evidence/26-usc-63/README.md`. It has not been run for this scope. A publisher may revise a page; a
mismatch is a finding and never "fixed" by editing a pin.

Native check and domain review stay two records in `coverage/rules.json` (`nativeCheck`, `domainReview`). A replay
receipt is a native result; it never sets `domainReview`.

## 8. Proposed engineering step

Title: **§ 63(c) 2025: add `Section63.basic2025` for the "other" category, with replay examples.**

- Add `scope2025 : RuleScope`, period `calendarYear 2025`. Primary source `enactment.htm`; supporting sources
  `olrc-119-120.htm` and `rp-25-32.pdf`; all at tax-sources `c37cc92`, manifest `evidence/26-usc-63/sources.json`.
- `basic2025` returns `determined 15750` for `.other`, `outsideScope "deduction category"` for the other three
  categories, and the same eligibility results as `basic2024`.
- Add the "to add" examples from section 9 to `CraneQTests.lean`. Leave `basic2024`, `standard2024` and the
  Framework unchanged. If an example fails, stop and file the finding; do not change rule code to fit.
- Add one `coverage/rules.json` entry for `basic2025`, both records `pending`. Add its row to the README table.
- Gate with `sh toolchain/native-check.sh`. Record the merge commit in section 6.
- Out of scope: other categories, period selection, § 7703 composition, any domain judgment.

## 9. Fictional examples

All filers and facts are invented. "Today" shows where each lives on `main` at `b5bb03b`.

| Id | Fictional facts | Call | Expected | Today |
| --- | --- | --- | --- | --- |
| H1 | Filer K, calendar 2024 | `basic2024 (federal 2024) (some .ordinary) (some .other)` | `determined 14600` | `CraneQTests.lean` |
| H2 | Filer K, calendar 2025 | `basic2025 (federal 2025) (some .ordinary) (some .other)` | `determined 15750` | to add |
| H3 | Filer K, calendar 2025 | same as H2 | `≠ determined 15000` (by `decide`) | to add |
| H4 | Filer K's 2025 facts sent to the 2024 rule | `basic2024 (federal 2025) none none` | `outsideScope "taxable period"` | `CraneQTests.lean` |
| H5 | Filer K's 2024 facts sent to the 2025 rule | `basic2025 (federal 2024) (some .ordinary) (some .other)` | `outsideScope "taxable period"` | to add |
| H6 | Filer K, calendar 2026 | `basic2025 (federal 2026) (some .ordinary) (some .other)` | `outsideScope "taxable period"` | to add |
| H7 | Filer L, head of household, 2025 | `basic2025 (federal 2025) (some .ordinary) (some .headOfHousehold)` | `outsideScope "deduction category"` | to add |
| H8 | Filer M, eligibility not reviewed, 2025 | `basic2025 (federal 2025) none (some .other)` | `unresolved "ordinary deduction eligibility"` | to add |
| H9 | Filer N, can be claimed as a dependent, 2025 | `basic2025 (federal 2025) (some .specialTreatment) none` | `outsideScope "election, limitation, or special treatment"` | to add |
| H10 | Filer K, fiscal year | `basic2025 ⟨some .usFederal, some .otherPeriod⟩ none none` | `outsideScope "taxable period"` | to add |
| H11 | Filer K, no jurisdiction given, 2025 | `basic2025 ⟨none, some (.calendarYear 2025)⟩ none none` | `unresolved "jurisdiction"` | to add |

Each example is a Lean `example ... := rfl` (H3 by `decide`), so a wrong result fails the build.
