import CraneQ.Framework
import CraneQ.US.IRC.Section1001
import CraneQ.US.Forms.Form8949

namespace CraneQ.Properties
open CraneQ

/-- A present jurisdiction that differs from the scope is outside scope for every run. -/
theorem jurisdiction_mismatch (scope : RuleScope) (ctx : Context) (j : Jurisdiction)
    (run : Unit → Outcome α) (hj : ctx.jurisdiction = some j)
    (hne : j ≠ scope.jurisdiction) :
    scope.evaluate ctx run = .outsideScope "jurisdiction" := by
  obtain ⟨jo, po⟩ := ctx
  have hj' : jo = some j := hj
  subst hj'
  simp [RuleScope.evaluate, hne]

/-- A present period that differs from the scope is outside scope for every run. -/
theorem period_mismatch (scope : RuleScope) (ctx : Context) (t : TaxPeriod)
    (run : Unit → Outcome α) (hp : ctx.period = some t)
    (hne : t ≠ scope.period) :
    ∃ b, scope.evaluate ctx run = .outsideScope b := by
  obtain ⟨jo, po⟩ := ctx
  have hp' : po = some t := hp
  subst hp'
  cases jo with
  | none => exact ⟨"taxable period", by simp [RuleScope.evaluate, hne]⟩
  | some j =>
    by_cases hj : j = scope.jurisdiction
    · exact ⟨"taxable period", by simp [RuleScope.evaluate, hj, hne]⟩
    · exact ⟨"jurisdiction", by simp [RuleScope.evaluate, hj]⟩

/-- Both present and matching runs the rule. -/
theorem matching_runs (scope : RuleScope) (run : Unit → Outcome α) :
    scope.evaluate ⟨some scope.jurisdiction, some scope.period⟩ run = run () := by
  simp [RuleScope.evaluate]

/-- A known period mismatch wins over a missing jurisdiction. -/
theorem mismatch_beats_missing (scope : RuleScope) (t : TaxPeriod)
    (run : Unit → Outcome α) (hne : t ≠ scope.period) :
    scope.evaluate ⟨none, some t⟩ run = .outsideScope "taxable period" := by
  simp [RuleScope.evaluate, hne]

/-- In scope, realized gain is proceeds minus cost in signed cents. -/
theorem realized_in_scope (ctx : Context) (proceeds cost : Cents)
    (hctx : ctx = ⟨some .usFederal, some (.calendarYear 2024)⟩) :
    CraneQ.US.IRC.Section1001.realized2024 ctx (some proceeds) (.common cost) =
      .determined ⟨Int.ofNat proceeds.val - Int.ofNat cost.val⟩ := by
  subst hctx
  first
    | rfl
    | simp [CraneQ.US.IRC.Section1001.realized2024,
        CraneQ.US.IRC.Section1001.scope2024, RuleScope.evaluate]

/-- In scope, Form 8949 column (h) is d minus e plus g in signed dollars. -/
theorem columnH_in_scope (ctx : Context) (d e : Dollars) (g : SignedDollars)
    (hctx : ctx = ⟨some .usFederal, some (.calendarYear 2024)⟩) :
    CraneQ.US.Forms.Form8949.columnH2024 ctx (some d) (some e) (some g) =
      .determined ⟨Int.ofNat d.val - Int.ofNat e.val + g.val⟩ := by
  subst hctx
  first
    | rfl
    | simp [CraneQ.US.Forms.Form8949.columnH2024,
        CraneQ.US.Forms.Form8949.scope2024, RuleScope.evaluate]

end CraneQ.Properties
