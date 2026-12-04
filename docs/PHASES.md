# Phases

The YAML block is authoritative; the prose after it is a mirror for reading. Each phase lists the
verification command that checks its acceptance criteria; native arm64 Darwin Lean compilation and
live `craneq-witness` execution run strictly inside a container pod (`M2`).

```yaml
schema: phases/v1
current_phase: M1
updated: 2026-12-03
updated_by: veronaimars
phases:
  - id: M0
    title: Core 3-valued framework, 2024 federal modules, and pinned Lean bootstrap
    status: done
    depends_on: []
    subphases:
      - id: M0.1
        title: Framework, initial 2024 IRC/Form modules, tests, and toolchain source pins
        status: done
        deliverables:
          - id: M0.1-d1
            done: true
            desc: CraneQ/Framework.lean defines Jurisdiction, TaxPeriod, Context, SourceRef, RuleScope, and 3-valued Outcome
          - id: M0.1-d2
            done: true
            desc: 2024 modules implemented for Section7703, Section63, Section1001, PropertyBasis, and Form8949 with synthetic examples in CraneQTests.lean
          - id: M0.1-d3
            done: true
            desc: lean-toolchain, toolchain/sources.lock, toolchain/native-check.sh, coverage/rules.json, toolchain/check-coverage.pl, and toolchain/check-source-refs.sh pin Lean v4.35.0 and verify all 7 public entry points
        acceptance:
          - id: M0.1-a1
            met: true
            check: perl toolchain/check-coverage.pl passes across all 7 public entry points with nativeCheck receipts recorded in coverage/rules.json
            method: static
  - id: M1
    title: Decoupled graphula.witness/v1 JSONL witness evaluator and CLI
    status: in_progress
    depends_on: [M0]
    subphases:
      - id: M1.1
        title: Pure Lean JSONL codec, unit discipline, standalone witness tests, and craneq-witness executable
        status: in_progress
        deliverables:
          - id: M1.1-d1
            done: true
            desc: CraneQ/Witness.lean implements zero-dep RFC 8259 JSONL decoding, strict float rejection, canonical unit enforcement, and all 8 witness rule dispatch arms
          - id: M1.1-d2
            done: true
            desc: CraneQWitness.lean provides streaming stdin/stdout JSONL runner with per-line flush declared as [[lean_exe]] craneq-witness and standalone CraneQWitnessTests.lean compile-time rfl examples
        acceptance:
          - id: M1.1-a1
            met: true
            check: perl toolchain/check-coverage.pl stays green with zero modifications to CraneQ/Framework.lean, CraneQ/US/**, CraneQTests.lean, or coverage/rules.json
            method: static
          - id: M1.1-a2
            met: false
            check: full Lean v4.35.0 compilation of CraneQ, CraneQTests, CraneQWitnessTests, and craneq-witness plus live JSONL execution completes in M2 pod gate
            method: manual
  - id: M2
    title: Native Darwin arm64 container pod build and live witness execution
    status: todo
    depends_on: [M1]
    subphases:
      - id: M2.1
        title: Native stage1 Lean build of CraneQ, CraneQTests, CraneQWitnessTests, and craneq-witness
        status: todo
        deliverables:
          - id: M2.1-d1
            done: false
            desc: toolchain/native-check.sh compiles CraneQ, CraneQTests, CraneQWitnessTests, and craneq-witness from clean git archive in native arm64 Darwin pod
          - id: M2.1-d2
            done: false
            desc: built craneq-witness executable passes live JSONL round-trip and invalid-input exit-code checks
        acceptance:
          - id: M2.1-a1
            met: false
            check: sh toolchain/native-check.sh and live craneq-witness JSONL checks run inside a native arm64 Darwin container pod
            method: manual
  - id: M3
    title: Capital dispositions, Schedule D, and historical amendment replay
    status: todo
    depends_on: [M2]
```

## Prose mirror

### M0 — Core framework and 2024 federal exercises ✅
Core `Outcome` framework, initial 2024 modules (`Section7703`, `Section63`, `Section1001`,
`PropertyBasis`, `Form8949`), synthetic `CraneQTests.lean`, source-reference checks, and
reproducible Lean v4.35.0 source bootstrap are in place. Coverage records are checked by
`perl toolchain/check-coverage.pl`; tax-domain review remains independent and ongoing.

### M1 — `graphula.witness/v1` JSONL witness runner 🟡
`CraneQ/Witness.lean`, `CraneQWitness.lean`, and standalone `CraneQWitnessTests.lean` implement
the zero-dependency JSONL contract and compile-time `rfl` examples without modifying
`CraneQTests.lean`. `M1` stays `in_progress` until compiled and executed in a native arm64 Darwin
pod (`M2`).

### M2 — Native arm64 Darwin pod compilation and runtime witness gate ⬜
Runs `toolchain/native-check.sh` (including `lake build` and `toolchain/check-source-refs.sh`) and
exercises the compiled `craneq-witness` executable inside an approved container pod.

### M3 — Capital dispositions, Schedule D, and historical amendment replay ⬜
Heading only until M2 is green.
