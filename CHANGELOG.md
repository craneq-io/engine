# Changelog

This file lists the changes to the CraneQ engine that matter to people who call it.

## Unreleased

### Changed

- **Breaking:** amounts now have their own types, defined in `CraneQ.Framework`: `Cents`, `Dollars`, `SignedCents` and `SignedDollars`. `Section63` takes and returns `Dollars`. `Form8949.columnH2024` takes `Dollars` and `SignedDollars` and returns `SignedDollars`. `Section1001` and `PropertyBasis` take `Cents`. `PropertyBasis.adjusted2024` returns the gain and loss bases in `Cents`, and `Section1001.realized2024` and `PropertyBasis.realized2024` return `SignedCents`. Code that passes plain `Nat` or `Int` values has to change. Numerals still work where the expected type is known, for example `(5 : Dollars)`, and a `Cents` value is rejected where `Dollars` is expected (#57).

### Added

- Theorems in `CraneQ/Properties.lean`:
  - A jurisdiction or period that does not match the rule's scope always gives an outside-scope result, and a matching context runs the rule. In scope, `Section1001.realized2024` is proceeds minus basis, and Form 8949 column (h) is (d) − (e) + (g) (#66).
  - Missing inputs never decide. Every determined result of the seven entry points requires a matching jurisdiction and period and the inputs that entry point needs (#69).
  - For an outright gift, the loss basis never exceeds the carryover basis. The realized result is zero from the loss basis through the carryover basis inclusive, proceeds minus the carryover basis above it, and proceeds minus the loss basis below it (#71).
  - The standard deduction is a determined basic amount plus the established additional amount. An ordinary purchase realizes proceeds minus the sum of cost and capital additions, losses included (#72).
- Theorems in `CraneQ/US/IRC/Section7703.lean` for § 7703(a): the death evidence selects the assessment time, unresolved death evidence selects no time, and only the facts at the selected time matter (#56).
- `check.sh` runs the build, the coverage check, the changelog check and the source-reference check in one command and stops at the first failure (#55).
- `toolchain/source-impact.pl` lists the entry points whose cited manifest or artifact digest differs between two revisions of a local `tax-sources` repository (#70).
- Each entry in `coverage/rules.json` has a `reproduction` record for an independent rerun. It starts as pending (#62).
- `LICENSE` and `NOTICE`: the engine is licensed under the Apache License 2.0 (#58).
- `docs/scope/first-historical-replay.md` sets the scope of the first historical replay, § 63(c) for calendar 2024 and 2025 (#63).

### Removed

- `toolchain/native-check.sh`. Use `sh check.sh` instead (#55).

All seven public entry points are still waiting for their tax-law review.
