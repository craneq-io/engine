import CraneQ.Framework
import CraneQ.US.IRC.Section1001
import CraneQ.US.Forms.Form8949
import CraneQ.US.IRC.Section7703
import CraneQ.US.IRC.Section63
import CraneQ.US.IRC.PropertyBasis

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

open CraneQ.US.IRC
open CraneQ.US.Forms

/-- A determination requires both scope fields to match and the rule to determine. -/
private theorem determined_scope {scope : RuleScope} {ctx : Context}
    {run : Unit → Outcome α} {v : α}
    (h : scope.evaluate ctx run = .determined v) :
    ctx.jurisdiction = some scope.jurisdiction ∧ ctx.period = some scope.period ∧
      run () = .determined v := by
  obtain ⟨jo, po⟩ := ctx
  cases jo with
  | none =>
    cases po with
    | none => simp [RuleScope.evaluate] at h
    | some t =>
      by_cases ht : t = scope.period <;> simp [RuleScope.evaluate, ht] at h
  | some j =>
    by_cases hj : j = scope.jurisdiction
    · subst j
      cases po with
      | none => simp [RuleScope.evaluate] at h
      | some t =>
        by_cases ht : t = scope.period
        · subst t
          exact ⟨rfl, rfl, by simpa only [matching_runs] using h⟩
        · simp [RuleScope.evaluate, ht] at h
    · simp [RuleScope.evaluate, hj] at h

-- Counterexample to requiring both snapshots: with no death during the year,
-- unmarried at year close and unresolved at death still determines treatedAsUnmarried.
/-- Section 7703 requires a selected time and relationship evidence at that time. -/
theorem section7703_determined (ctx : Context) (death : Section7703.DeathEvidence)
    (factsAt : Section7703.AssessmentTime → Section7703.Relationship)
    (v : Section7703.Assessment)
    (h : Section7703.evaluate2024 ctx death factsAt = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      ∃ t, Section7703.assessmentTime death = some t ∧ factsAt t ≠ .unresolved := by
  unfold Section7703.evaluate2024 at h
  obtain ⟨hj, hp, hr⟩ := determined_scope h
  refine ⟨hj, hp, ?_⟩
  cases death with
  | unresolved => simp [Section7703.assess, Section7703.assessmentTime] at hr
  | noSpouseDeathDuringYear =>
    refine ⟨.yearClose, rfl, ?_⟩
    intro hu
    simp [Section7703.assess, Section7703.assessmentTime, hu] at hr
  | spouseDiedDuringYear =>
    refine ⟨.timeOfSpouseDeath, rfl, ?_⟩
    intro hu
    simp [Section7703.assess, Section7703.assessmentTime, hu] at hr

/-- The basic deduction requires ordinary eligibility and a category. -/
theorem section63_basic_determined (ctx : Context)
    (eligibility : Option Section63.DeductionCase)
    (category : Option Section63.BasicCategory) (v : Dollars)
    (h : Section63.basic2024 ctx eligibility category = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      eligibility = some .ordinary ∧ ∃ k, category = some k := by
  unfold Section63.basic2024 at h
  obtain ⟨hj, hp, hr⟩ := determined_scope h
  refine ⟨hj, hp, ?_⟩
  cases eligibility with
  | none => simp at hr
  | some d => cases d <;> cases category <;> simp_all

/-- The standard deduction also requires an established additional amount. -/
theorem section63_standard_determined (ctx : Context)
    (eligibility : Option Section63.DeductionCase)
    (category : Option Section63.BasicCategory) (additional : Option Dollars) (v : Dollars)
    (h : Section63.standard2024 ctx eligibility category additional = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      eligibility = some .ordinary ∧ (∃ k, category = some k) ∧ ∃ a, additional = some a := by
  unfold Section63.standard2024 at h
  cases hb : Section63.basic2024 ctx eligibility category with
  | determined basic =>
    obtain ⟨hj, hp, he, hc⟩ := section63_basic_determined ctx eligibility category basic hb
    refine ⟨hj, hp, he, hc, ?_⟩
    cases additional with
    | none => simp [hb] at h
    | some a => exact ⟨a, rfl⟩
  | unresolved _ => simp [hb] at h
  | outsideScope _ => simp [hb] at h

/-- A determined basic deduction plus any established additional amount gives the standard deduction. -/
theorem section63_standard_sum (ctx : Context)
    (eligibility : Option Section63.DeductionCase)
    (category : Option Section63.BasicCategory) (b a : Dollars)
    (h : Section63.basic2024 ctx eligibility category = .determined b) :
    Section63.standard2024 ctx eligibility category (some a) =
      .determined ⟨b.val + a.val⟩ := by
  simp only [Section63.standard2024, h]

/-- Section 1001 requires proceeds and a common adjusted basis. -/
theorem section1001_determined (ctx : Context) (amount : Option Cents)
    (basis : Section1001.BasisEvidence) (v : SignedCents)
    (h : Section1001.realized2024 ctx amount basis = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      (∃ p, amount = some p) ∧ ∃ c, basis = .common c := by
  unfold Section1001.realized2024 at h
  obtain ⟨hj, hp, hr⟩ := determined_scope h
  refine ⟨hj, hp, ?_⟩
  cases basis <;> cases amount <;> simp_all

/-- Adjusted basis requires complete purchase or outright gift evidence. -/
theorem propertyBasis_adjusted_determined (ctx : Context) (facts : PropertyBasis.BasisFacts)
    (v : PropertyBasis.AdjustedBasis)
    (h : PropertyBasis.adjusted2024 ctx facts = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      ((∃ c a, facts = .ordinaryPurchase (some c) (some a)) ∨
        ∃ b f, facts = .outrightGift (some b) (some f)) := by
  unfold PropertyBasis.adjusted2024 at h
  obtain ⟨hj, hp, hr⟩ := determined_scope h
  refine ⟨hj, hp, ?_⟩
  cases facts with
  | ordinaryPurchase cost additions => cases cost <;> cases additions <;> simp_all
  | outrightGift b f => cases b <;> cases f <;> simp_all
  | unclassified => simp at hr
  | specialTreatment => simp at hr

/-- Both the common and dual basis branches require proceeds and complete basis facts. -/
theorem propertyBasis_realized_determined (ctx : Context) (proceeds : Option Cents)
    (facts : PropertyBasis.BasisFacts) (v : SignedCents)
    (h : PropertyBasis.realized2024 ctx proceeds facts = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      (∃ p, proceeds = some p) ∧
      ((∃ c a, facts = .ordinaryPurchase (some c) (some a)) ∨
        ∃ b f, facts = .outrightGift (some b) (some f)) := by
  unfold PropertyBasis.realized2024 at h
  cases hb : PropertyBasis.adjusted2024 ctx facts with
  | determined basis =>
    obtain ⟨hj, hp, hf⟩ := propertyBasis_adjusted_determined ctx facts basis hb
    refine ⟨hj, hp, ?_, hf⟩
    rw [hb] at h
    dsimp only at h
    by_cases heq : (basis.gainCents == basis.lossCents) = true
    · rw [ite_eq_left heq] at h
      exact (section1001_determined ctx proceeds (.common basis.gainCents) v h).2.2.1
    · rw [ite_eq_right heq] at h
      cases proceeds with
      | none => simp at h
      | some p => exact ⟨p, rfl⟩
  | unresolved _ => simp [hb] at h
  | outsideScope _ => simp [hb] at h

/-- In federal calendar 2024, an ordinary purchase realizes proceeds minus the sum of
cost and capital additions in signed cents, including losses. -/
theorem purchase_realized (p c d : Cents) :
    PropertyBasis.realized2024 ⟨some .usFederal, some (.calendarYear 2024)⟩
      (some p) (.ordinaryPurchase (some c) (some d)) =
      .determined ⟨Int.ofNat p.val - Int.ofNat (c.val + d.val)⟩ := by
  have hadj : PropertyBasis.adjusted2024 ⟨some .usFederal, some (.calendarYear 2024)⟩
      (.ordinaryPurchase (some c) (some d)) =
      .determined ⟨⟨c.val + d.val⟩, ⟨c.val + d.val⟩⟩ := rfl
  simp only [PropertyBasis.realized2024, hadj, beq_self_eq_true, if_true]
  exact realized_in_scope _ p ⟨c.val + d.val⟩ rfl

/-- An outright gift's loss basis never exceeds its carryover basis. -/
theorem gift_loss_basis_le (b f : Cents) : min b.val f.val ≤ b.val :=
  Nat.min_le_left _ _

private theorem gift_adjusted (b f : Cents) :
    PropertyBasis.adjusted2024 ⟨some .usFederal, some (.calendarYear 2024)⟩
      (.outrightGift (some b) (some f)) =
      .determined ⟨b, ⟨min b.val f.val⟩⟩ := rfl

/-- An outright gift realizes zero from the loss basis through the carryover basis inclusive. -/
theorem gift_realized_zero (b f p : Cents)
    (hlo : min b.val f.val ≤ p.val) (hhi : p.val ≤ b.val) :
    PropertyBasis.realized2024 ⟨some .usFederal, some (.calendarYear 2024)⟩
      (some p) (.outrightGift (some b) (some f)) = .determined 0 := by
  simp only [PropertyBasis.realized2024, gift_adjusted]
  split
  · next heq =>
      have hb : b.val = min b.val f.val := congrArg Cents.val (eq_of_beq heq)
      have hp : p.val = b.val := Nat.le_antisymm hhi (hb ▸ hlo : b.val ≤ p.val)
      rw [realized_in_scope _ p b rfl, hp, Int.sub_self]
      rfl
  · rw [ite_eq_right (Nat.not_lt_of_ge hhi), ite_eq_right (Nat.not_lt_of_ge hlo)]

/-- Above the carryover basis, an outright gift realizes proceeds minus that basis. -/
theorem gift_realized_gain (b f p : Cents) (h : b.val < p.val) :
    PropertyBasis.realized2024 ⟨some .usFederal, some (.calendarYear 2024)⟩
      (some p) (.outrightGift (some b) (some f)) =
      .determined ⟨Int.ofNat p.val - Int.ofNat b.val⟩ := by
  simp only [PropertyBasis.realized2024, gift_adjusted]
  split
  · exact realized_in_scope _ p b rfl
  · rfl

/-- Below the loss basis, an outright gift realizes proceeds minus the loss basis. -/
theorem gift_realized_loss (b f p : Cents) (h : p.val < min b.val f.val) :
    PropertyBasis.realized2024 ⟨some .usFederal, some (.calendarYear 2024)⟩
      (some p) (.outrightGift (some b) (some f)) =
      .determined ⟨Int.ofNat p.val - Int.ofNat (min b.val f.val)⟩ := by
  simp only [PropertyBasis.realized2024, gift_adjusted]
  split
  · next heq =>
      have hb : b.val = min b.val f.val := congrArg Cents.val (eq_of_beq heq)
      rw [realized_in_scope _ p b rfl, ← hb]
  · have hp := Nat.le_trans (Nat.le_of_lt h) (gift_loss_basis_le b f)
    rw [ite_eq_right (Nat.not_lt_of_ge hp)]

/-- Form 8949 column (h) requires established amounts in columns (d), (e) and (g). -/
theorem form8949_columnH_determined (ctx : Context) (proceeds basis : Option Dollars)
    (adjustment : Option SignedDollars) (v : SignedDollars)
    (h : Form8949.columnH2024 ctx proceeds basis adjustment = .determined v) :
    ctx.jurisdiction = some .usFederal ∧ ctx.period = some (.calendarYear 2024) ∧
      (∃ d, proceeds = some d) ∧ (∃ e, basis = some e) ∧ ∃ g, adjustment = some g := by
  unfold Form8949.columnH2024 at h
  obtain ⟨hj, hp, hr⟩ := determined_scope h
  refine ⟨hj, hp, ?_⟩
  cases proceeds <;> cases basis <;> cases adjustment <;> simp_all

end CraneQ.Properties
