import CraneQ.Framework

namespace CraneQ.US.Forms.Form8949

def scope2024 : RuleScope := {
  jurisdiction := .usFederal
  period := .calendarYear 2024
  primarySource := ⟨"697f6e4e373b8b8b506cd15f9610c26a204fd0d6", "registry/us-federal.json",
    "https://www.irs.gov/pub/irs-prior/f8949--2024.pdf", "2024 Form 8949, column (h)"⟩
  supportingSources := [⟨"697f6e4e373b8b8b506cd15f9610c26a204fd0d6", "registry/us-federal.json",
    "https://www.irs.gov/pub/irs-prior/i8949--2024.pdf", "2024 Instructions for Form 8949, columns (d)–(h)"⟩]
}

/-- One applicable row with established column amounts in a consistent whole-dollar
reporting convention. Supply some 0 for a confirmed blank (g). Classification,
rounding, adjustment codes and eligibility to omit the form are upstream decisions. -/
def columnH2024 (ctx : Context) (proceeds basis : Option Dollars) (adjustment : Option SignedDollars) :
    Outcome SignedDollars :=
  scope2024.evaluate ctx fun _ =>
    match proceeds, basis, adjustment with
    | some d, some e, some g => .determined ⟨Int.ofNat d.val - Int.ofNat e.val + g.val⟩
    | none, _, _ => .unresolved "column (d)"
    | _, none, _ => .unresolved "column (e)"
    | _, _, none => .unresolved "column (g)"

end CraneQ.US.Forms.Form8949
