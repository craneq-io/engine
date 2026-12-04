# Roadmap

Grouped by milestone. Delivery state lives in [`docs/PHASES.md`](docs/PHASES.md). Maintainer
Lean builds run in native arm64 Darwin container pods via
[`toolchain/native-check.sh`](toolchain/native-check.sh), alongside
[`toolchain/check-coverage.pl`](toolchain/check-coverage.pl) and
[`toolchain/check-source-refs.sh`](toolchain/check-source-refs.sh).

## M0 — Core framework and 2024 federal exercises

- 3-valued `Outcome` (`determined`, `unresolved`, `outsideScope`) and `RuleScope` provenance model
  in [`CraneQ/Framework.lean`](CraneQ/Framework.lean).
- Initial 2024 statutory modules with pinned `craneq-io/tax-sources` manifests,
  [`coverage/rules.json`](coverage/rules.json), and synthetic
  [`CraneQTests.lean`](CraneQTests.lean) examples:
  - `CraneQ.US.IRC.Section7703` (`§ 7703(a)`)
  - `CraneQ.US.IRC.Section63` (`§ 63(c)` basic and standard deduction)
  - `CraneQ.US.IRC.Section1001` (`§ 1001(a)` realized gain/loss)
  - `CraneQ.US.IRC.PropertyBasis` (`§§ 1011, 1012, 1015, 1016` ordinary purchase and post-1920 gift)
  - `CraneQ.US.Forms.Form8949` (2024 column `(h)` worksheet)
- Reproducible `leanprover/lean4:v4.35.0` source bootstrap and source-reference verification in
  `toolchain/`.

## M1 — Decoupled `graphula.witness/v1` JSONL witness runner

- Zero-dependency RFC 8259 JSONL evaluator in [`CraneQ/Witness.lean`](CraneQ/Witness.lean),
  streaming CLI executable `craneq-witness` ([`CraneQWitness.lean`](CraneQWitness.lean)), and
  standalone compile-time `rfl` examples in [`CraneQWitnessTests.lean`](CraneQWitnessTests.lean)
  exposing all implemented 2024 rules for deterministic differential cross-checking by external
  runtimes.

## M2 — Native arm64 Darwin pod compilation and runtime witness gate

- Clean-archive `lake build` of `CraneQ`, `CraneQTests`, `CraneQWitnessTests`, and `craneq-witness`
  via [`toolchain/native-check.sh`](toolchain/native-check.sh) inside a native arm64 Darwin
  container pod, plus live `craneq-witness` JSONL execution verification.

## M3 — Capital dispositions, Schedule D, and enacted amendment replay

- Formalize 2024 capital asset classification (`§ 1221`), short-/long-term gain/loss (`§ 1222`),
  holding periods (`§ 1223`), limitations/carryovers (`§§ 1211–1212`), wash sales (`§ 1091`), and
  historical replay across enacted amendments (e.g., P.L. 119-21 § 70102 for `§ 63`).
