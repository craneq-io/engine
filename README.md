<!-- markframe:start -->
<p align="center">
  <img src="./brand/readme/hero.svg" width="100%" alt="CraneQ Engine -- 26 U.S.C. in Lean 4. Pinned &amp; verifiable."/>
</p>

<p align="center">
  <a href="CraneQ/US/IRC/Section7703.lean"><img src="./brand/readme/nav-section-7703.svg" alt="Section 7703"/></a>&nbsp;
  <a href="coverage/rules.json"><img src="./brand/readme/nav-coverage.svg" alt="Coverage"/></a>&nbsp;
  <a href="CraneQTests.lean"><img src="./brand/readme/nav-tests.svg" alt="Tests"/></a>&nbsp;
  <a href="#build-and-check"><img src="./brand/readme/nav-build-check.svg" alt="Build &amp; Check"/></a>
</p>

<p align="center">
  <a href="CraneQ/US/IRC/Section7703.lean"><img src="./brand/readme/card-marital-status-pilot.svg" width="48.8%" alt="Marital Status Pilot"/></a>&nbsp;
  <a href="#federal-calendar-year-2024-exercises"><img src="./brand/readme/card-63-1001-exercises.svg" width="48.8%" alt="§ 63 &amp; § 1001 Exercises"/></a>
  <br/>
  <a href="CraneQ/US/IRC/PropertyBasis.lean"><img src="./brand/readme/card-propertybasis-form-8949.svg" width="48.8%" alt="PropertyBasis &amp; Form 8949"/></a>&nbsp;
  <a href="coverage/rules.json"><img src="./brand/readme/card-native-build-source-checks.svg" width="48.8%" alt="Native Build &amp; Source Checks"/></a>
</p>

---
<!-- markframe:end -->

# CraneQ Engine

CraneQ translates provisions of the US tax code into Lean definitions with traceable sources and examples. Its first module models a small question: *when do we examine a person's marital status, and what does a qualifying legal-separation decree do to the result?*

## First rule · 26 U.S.C. § 7703(a)

The module covers the general rule in paragraphs (1) and (2) of the **2024 edition**. Its scope is part V of subchapter B of chapter 1 and provisions that refer to subsection (a). A caller first establishes that scope. [GPO section text and historical notes](https://www.govinfo.gov/content/pkg/USCODE-2024-title26/html/USCODE-2024-title26-subtitleF-chap79-sec7703.htm)

| Input | How the model uses it |
| --- | --- |
| Death evidence | Select the individual's taxable-year close by default. If their spouse died during that taxable year, assess at the time of death. A caller must establish the individual's year boundaries and the timing of the event. |
| Relationship at the selected time | Supply an established marriage, an unmarried relationship status, or legal separation under a qualifying divorce or separate-maintenance decree. A qualifying decree produces an unmarried finding. |
| Missing evidence | An unresolved death timeline yields an unresolved time and finding. Unresolved relationship evidence yields an unresolved finding at the selected time. |

For example, suppose a spouse dies in October. A reviewer establishes that the couple was married without a qualifying decree at that time. The rule evaluates the October facts even though the surviving individual is widowed at year-end. The result is scoped to subsection (a).

The pilot handles a single spousal relationship. It assumes someone has already interpreted marriage validity, the legal effect of any decree, and the timing of death under applicable law. Remarriage, competing evidence, subsection (b)'s household tests, filing-status selection, and return eligibility require separate review. Edition year identifies the text used here. Selecting the legally applicable version for any particular taxable year remains an upstream task.

- [Lean implementation](CraneQ/US/IRC/Section7703.lean)
- [Executable boundary examples](CraneQTests.lean)
- [Pinned source manifest](https://github.com/craneq-io/tax-sources/blob/02fea4bcd27455446b9c1be853d52e18ad8dd860/manifests/usc/26/7703/2024.json)
- GPO granule `USCODE-2024-title26-subtitleF-chap79-sec7703`, HTML SHA-256 `e88d61d4c0c8709e650c77ae37a3a9b123b828a85d9407e0dbc58f31df811938`.

The initial translation is a review candidate. Its status is recorded per entry point in the [coverage record](coverage/rules.json), which keeps the build result and the domain review separate. The reproduction record is an independent reviewer's rerun at the entry's `nativeCheck` revision; it starts pending and only that reviewer fills it.

## What the engine covers today

All seven public entry points in `coverage/rules.json` cover US federal calendar year 2024 only. For each, `domainReview` is pending. No tax-law review has been done. The engine is not tax advice.

The theorems in `CraneQ/Properties.lean` prove that every determined result requires a matching jurisdiction and period. The proof column gives further claims for every input meeting the stated conditions. The last column gives examples from `CraneQTests.lean` without a corresponding general theorem in `CraneQ/Properties.lean`.

| Public entry point | Computation | Proved for every applicable input | Examples only |
| --- | --- | --- | --- |
| `CraneQ.US.IRC.Section7703.evaluate2024` | Assessment time and marital finding | A determination requires a selected time and resolved relationship evidence at that time. | A qualifying decree at year close yields an unmarried finding. |
| `CraneQ.US.IRC.Section63.basic2024` | Basic standard deduction in dollars | A determination requires ordinary eligibility and a known category. | A joint return yields $29,200 and a head of household yields $21,900. |
| `CraneQ.US.IRC.Section63.standard2024` | Standard deduction in dollars | A determination also requires a known additional amount. Given a determined basic amount and an additional amount, the result is their sum. | A joint return with an additional $1,550 yields $30,750. |
| `CraneQ.US.IRC.Section1001.realized2024` | Realized gain or loss in signed cents | Proceeds and a common adjusted basis are required. In scope, the result is proceeds minus that basis. | Different gain and loss bases yield an outside-scope result. |
| `CraneQ.US.IRC.PropertyBasis.adjusted2024` | Gain and loss bases in cents | A determination requires cost and capital additions for a purchase or carryover basis and gift-date fair market value for a gift. Gift loss basis is the lesser of those gift amounts. | Missing capital additions yield an unresolved result. |
| `CraneQ.US.IRC.PropertyBasis.realized2024` | Realized gain or loss on a purchase or gift in signed cents | Proceeds and complete basis facts are required. Purchases subtract cost plus additions from proceeds. Gifts yield zero between the bases inclusive, proceeds minus carryover basis above, and proceeds minus loss basis below. | Missing proceeds for a gift yield an unresolved result. |
| `CraneQ.US.Forms.Form8949.columnH2024` | Form 8949 column (h) in signed whole dollars | Columns (d), (e) and (g) are required. In scope, (h) equals (d) − (e) + (g). | Missing (g) yields an unresolved result naming column (g). |

`toolchain/source-impact.pl` looks up each cited manifest and artifact at two revisions in a local `tax-sources` repository. It lists each citing entry point whose manifest SHA-256 or recorded artifact SHA-256 differs between revisions. A changed source does not establish that the law changed.

```sh
perl toolchain/source-impact.pl --git-dir DIR --old REV --new REV --source-refs toolchain/SourceRefs.lean
```

## Build and check

Use Lean 4.35.0 and its matching Lake on `PATH` (see [lean-toolchain](lean-toolchain)).
The package has no external Lean dependencies. You also need a POSIX shell,
Perl with its core modules, Git and HTTPS access to
[tax-sources](https://github.com/craneq-io/tax-sources).

From the engine root, run

```sh
sh check.sh
```

The script stops at the first failure. It runs these steps in order.

1. `lake build` compiles the library and the examples. Each example states an
   expected result as a Lean equality, so a wrong result fails the build.
2. `perl toolchain/check-coverage.pl` checks that every public entry point has
   exactly one [coverage record](coverage/rules.json) and rejects stale entries.
3. `sh toolchain/check-source-refs.sh` fetches the pinned source revisions into
   a temporary directory in the checkout. It checks that the emitted entry points
   match coverage, each cited manifest names the artifact with a SHA-256 digest,
   and the README links match the cited revisions. It also checks for repeatable
   output and verifies that deliberately broken references fail.

For a source build of the [pinned Lean revision](https://github.com/leanprover/lean4/tree/eb6cafb7290e8bd5f2937522d8d804f58f02bafc),
[toolchain/sources.lock](toolchain/sources.lock) lists the source archives and
their SHA-256 digests. Applying [no-optional-tools.patch](toolchain/no-optional-tools.patch)
to Lean lets you configure CMake with `-DBUILD_AUXILIARY_TOOLS=OFF` to skip
CaDiCaL and leantar. The engine checks use the toolchain already on `PATH`.

The first recorded build passed at engine revision `c696b7998ef5d53d42fcc35994a89848508fb2e6`.
The coverage record tracks build results (`nativeCheck`) separately from legal
interpretation and effective-date review (`domainReview`).

The theorems in `CraneQ/Properties.lean` prove only the claims stated there for every input those claims cover, and other documented behaviour is shown by tests only. They are no legal review and do not show that the model matches the law; `domainReview` in the coverage record is the record for legal review.

## Federal calendar-year 2024 exercises

`CraneQ.Framework` gives each rule a jurisdiction, a supported taxable period
and citations into an immutable source manifest. A result can be determined,
unresolved because a fact is missing, or outside the modeled scope. The covered
period is an implementation decision separate from the edition of the Code.

| Entry point | Caller establishes | Result |
| --- | --- | --- |
| `Section7703.evaluate2024` | Part V of subchapter B of chapter 1 applies or another provision refers to § 7703(a), the death timeline and facts of one spousal relationship | Assessment time and marital finding |
| `Section63.basic2024` | Ordinary nonitemizer case and the § 63(c)(2) category | Basic standard deduction in whole dollars |
| `Section63.standard2024` | The same evidence plus the independently determined additional amount under § 63(c)(3) and (f) | Basic plus additional under § 63(c)(1) |

For a fictional eligible joint return in calendar 2024, the basic amount is
2 × $14,600 = $29,200. An independently established additional $1,550 yields
$30,750. An unknown additional amount leaves the sum unresolved. Separate
review establishes a joint return, qualifying surviving spouse or head of
household. A marital finding alone cannot supply that classification.

The deduction exercise excludes itemizers, § 63(c)(5) dependent limitations,
§ 63(c)(6) zero-deduction cases and special disaster-loss increases. It covers
only calendar 2024. Fiscal years beginning in 2024 also fall outside this pilot.
The residual category covers otherwise eligible unmarried individuals and married
individuals filing separately who fall outside the other named categories.
A later period needs its own source selection. The tests
are synthetic. Build results and domain review status for each entry
point are in the [coverage record](coverage/rules.json).
[2024 Code and IRS adjustment evidence](https://github.com/craneq-io/tax-sources/blob/c37cc9270c935e05cbebc6d57b14600f770c652a/evidence/26-usc-63/sources.json)

### Gain or loss on one brokerage disposition

`Section1001.realized2024` computes signed realized gain or loss in USD cents
under § 1001(a). The caller establishes a calendar-2024 disposition, its amount
realized under § 1001(b), and a § 1011 adjusted basis that applies to both gain
and loss. For a synthetic sale with $99.99 realized and a $100.00 adjusted
basis, the result is −1 cent. A blank basis in a brokerage record leaves the
result unresolved. A documented zero basis is a valid input.

Lot identification, basis adjustments and valuation happen upstream. Different
gain and loss bases fall outside this exercise. Recognition under § 1001(c),
loss deductibility, holding period, return reporting and form preparation require
separate rules and evidence. [2024 U.S. Code, § 1001](https://www.govinfo.gov/content/pkg/USCODE-2024-title26/html/USCODE-2024-title26-subtitleA-chap1-subchapO-partI-sec1001.htm) · [Pinned source manifest](https://github.com/craneq-io/tax-sources/blob/31ccc78a86544a02bb2db88c53459c819f6e75af/manifests/usc/26/1001/2024.json)

### Property basis and the 2024 disposition worksheet

[PropertyBasis](CraneQ/US/IRC/PropertyBasis.lean) computes gain and loss bases in cents for a single ordinary cash purchase with established capital additions, or an outright post-1920 gift meeting the documented assumptions. For a gift with $100 carryover basis and $80 gift-date fair market value, proceeds of $110 yield $10 realized gain, $90 yields zero, and $70 yields $10 realized loss. Depreciation, gift tax adjustments, lot identification, charitable bargain sales and other special treatments require separate rules. Use the special-treatment or unclassified input until the prerequisites are established.

[Form8949](CraneQ/US/Forms/Form8949.lean) computes column (h) from the established whole-dollar entries in (d), (e) and (g). This function accepts rows with numeric proceeds and basis. Rows with a prescribed blank basis or an EXPIRED entry require separate reporting treatment. The caller determines reported basis and signed adjustments under the instructions. This worksheet uses its own reporting units and does not implicitly convert the engine's cents to dollars. Both modules cite the [pinned federal sources](https://github.com/craneq-io/tax-sources/tree/697f6e4e373b8b8b506cd15f9610c26a204fd0d6). PropertyBasis's § 1001 reference uses the revision linked in the section above.
