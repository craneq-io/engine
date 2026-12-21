import CraneQ

namespace CraneQTests
open CraneQ.US.IRC.Section7703

-- A reviewer establishes a marriage at the close. A physical move alone does
-- not supply the legally effective decree represented by the second example.
example : assess .noSpouseDeathDuringYear (fun _ => .marriedWithoutQualifyingDecree) =
    ⟨some .yearClose, .married⟩ := rfl
example : assess .noSpouseDeathDuringYear (fun _ => .legallySeparatedUnderQualifyingDecree) =
    ⟨some .yearClose, .treatedAsUnmarried⟩ := rfl

-- One relationship, spouse died during the year. The year-end snapshot differs.
private def widowed : AssessmentTime → Relationship
  | .timeOfSpouseDeath => .marriedWithoutQualifyingDecree
  | .yearClose => .unmarried

example : assess .spouseDiedDuringYear widowed =
    ⟨some .timeOfSpouseDeath, .married⟩ := rfl
example : assess .spouseDiedDuringYear (fun _ => .legallySeparatedUnderQualifyingDecree) =
    ⟨some .timeOfSpouseDeath, .treatedAsUnmarried⟩ := rfl

-- Death after the close falls in the ordinary year-close branch.
example : assessmentTime .noSpouseDeathDuringYear = some .yearClose := rfl
example : assess .noSpouseDeathDuringYear (fun _ => .unmarried) =
    ⟨some .yearClose, .treatedAsUnmarried⟩ := rfl

-- Timing and evidence can each be missing independently.
example (facts : AssessmentTime → Relationship) :
    assess .unresolved facts = ⟨none, .unresolved⟩ := rfl
example : assess .noSpouseDeathDuringYear (fun _ => .unresolved) =
    ⟨some .yearClose, .unresolved⟩ := rfl

end CraneQTests

namespace CraneQTests.Framework
open CraneQ
open CraneQ.US.IRC

private def federal (year : Nat) : Context := ⟨some .usFederal, some (.calendarYear year)⟩

example : Section7703.evaluate2024 (federal 2024) .spouseDiedDuringYear
    (fun _ => .legallySeparatedUnderQualifyingDecree) =
    .determined ⟨some .timeOfSpouseDeath, .treatedAsUnmarried⟩ := rfl
example : Section7703.evaluate2024 (federal 2024) .unresolved (fun _ => .unmarried) =
    .unresolved "spousal death timeline" := rfl

example : Section63.basic2024 (federal 2024) (some .ordinary) (some .jointReturn) = .determined 29200 := rfl
example : Section63.basic2024 (federal 2024) (some .ordinary) (some .qualifyingSurvivingSpouse) = .determined 29200 := rfl
example : Section63.basic2024 (federal 2024) (some .ordinary) (some .headOfHousehold) = .determined 21900 := rfl
example : Section63.basic2024 (federal 2024) (some .ordinary) (some .other) = .determined 14600 := rfl
example : Section63.standard2024 (federal 2024) (some .ordinary) (some .jointReturn) (some 1550) =
    .determined 30750 := rfl
example : Section63.standard2024 (federal 2024) (some .ordinary) (some .other) (some 0) = .determined 14600 := rfl
example : Section63.standard2024 (federal 2024) (some .ordinary) (some .other) none =
    .unresolved "additional deduction amount" := rfl
example : Section63.basic2024 (federal 2024) none (some .other) =
    .unresolved "ordinary deduction eligibility" := rfl
example : Section63.basic2024 (federal 2024) (some .ordinary) none = .unresolved "deduction category" := rfl
example : Section63.basic2024 (federal 2024) (some .specialTreatment) none =
    .outsideScope "election, limitation, or special treatment" := rfl
example : Section63.basic2024 (federal 2025) none none = .outsideScope "taxable period" := rfl
example : Section63.basic2024 ⟨some (.other "US-CA"), none⟩ none none = .outsideScope "jurisdiction" := rfl
example : Section63.basic2024 ⟨none, some (.calendarYear 2024)⟩ none none = .unresolved "jurisdiction" := rfl
example : Section63.basic2024 ⟨some .usFederal, none⟩ none none = .unresolved "taxable period" := rfl

-- Whole dollars elaborate; cents in the same call position must not type-check.
example : Section63.standard2024 (federal 2024) (some .ordinary) (some .other) (some (5 : Dollars)) =
    .determined 14605 := rfl
#check_failure Section63.standard2024 (federal 2024) (some .ordinary) (some .other) (some (5 : Cents))

end CraneQTests.Framework

namespace CraneQTests.Disposition
open CraneQ
open CraneQ.US.IRC.Section1001

private def year2024 : Context := ⟨some .usFederal, some (.calendarYear 2024)⟩

-- Adjacent cent amounts exercise sign, equality and subtraction without truncation.
example : realized2024 year2024 (some 10001) (.common 10000) = .determined 1 := rfl
example : realized2024 year2024 (some 9999) (.common 10000) = .determined (-1) := rfl
example : realized2024 year2024 (some 10000) (.common 10000) = .determined 0 := rfl
example : realized2024 year2024 (some 125) (.common 0) = .determined 125 := rfl
example : realized2024 year2024 (some 125) .unresolved = .unresolved "adjusted basis" := rfl
example : realized2024 year2024 none (.common 0) = .unresolved "amount realized" := rfl
example : realized2024 year2024 none .unresolved = .unresolved "adjusted basis and amount realized" := rfl
example : realized2024 year2024 (some 10000) .differentGainAndLossBases =
    .outsideScope "different gain and loss bases" := rfl

end CraneQTests.Disposition

namespace CraneQTests.Property
open CraneQ
open CraneQ.US.IRC.PropertyBasis
open CraneQ.US.Forms.Form8949

private def ctx : Context := ⟨some .usFederal, some (.calendarYear 2024)⟩
private def gift : BasisFacts := .outrightGift (some 10000) (some 8000)

example : adjusted2024 ctx (.ordinaryPurchase (some 10000) (some 200)) = .determined ⟨10200, 10200⟩ := rfl
example : realized2024 ctx (some 10000) (.ordinaryPurchase (some 10000) (some 200)) = .determined (-200) := rfl
example : adjusted2024 ctx (.ordinaryPurchase (some 10000) none) = .unresolved "capital additions" := rfl
example : adjusted2024 ctx (.outrightGift (some 6000) (some 8000)) = .determined ⟨6000, 6000⟩ := rfl
example : adjusted2024 ctx (.outrightGift none (some 8000)) = .unresolved "carryover basis" := rfl
example : realized2024 ctx (some 10001) gift = .determined 1 := rfl
example : realized2024 ctx (some 10000) gift = .determined 0 := rfl
example : realized2024 ctx (some 9000) gift = .determined 0 := rfl
example : realized2024 ctx (some 8000) gift = .determined 0 := rfl
example : realized2024 ctx (some 7999) gift = .determined (-1) := rfl
example : realized2024 ctx none gift = .unresolved "amount realized" := rfl
example : adjusted2024 ctx .specialTreatment = .outsideScope "special basis or adjustment rule" := rfl
example : adjusted2024 ⟨some .usFederal, some (.calendarYear 2025)⟩ gift = .outsideScope "taxable period" := rfl
example : columnH2024 ctx (some 100) (some 120) (some 0) = .determined (-20) := rfl
example : columnH2024 ctx (some 100) (some 120) (some 20) = .determined 0 := rfl
example : columnH2024 ctx (some 120) (some 100) (some (-5)) = .determined 15 := rfl
example : columnH2024 ctx (some 120) none (some 0) = .unresolved "column (e)" := rfl
example : columnH2024 ctx (some 120) (some 100) none = .unresolved "column (g)" := rfl

end CraneQTests.Property

namespace CraneQTests.Evaluate2024
open CraneQ
open CraneQ.US.IRC
open CraneQ.US.IRC.Section7703

-- Fictional entry-point examples from docs/scope/first-cited-rule.md, section 5.
private def federal2024 : Context := ⟨some .usFederal, some (.calendarYear 2024)⟩

private def widowedFacts : AssessmentTime → Relationship
  | .timeOfSpouseDeath => .marriedWithoutQualifyingDecree
  | .yearClose => .unmarried

-- E1: married all of 2024, no decree, no spouse death.
example : Section7703.evaluate2024 federal2024 .noSpouseDeathDuringYear
    (fun _ => .marriedWithoutQualifyingDecree) =
    .determined ⟨some .yearClose, .married⟩ := rfl

-- E2: a final separate-maintenance decree is in force at year close.
example : Section7703.evaluate2024 federal2024 .noSpouseDeathDuringYear
    (fun _ => .legallySeparatedUnderQualifyingDecree) =
    .determined ⟨some .yearClose, .treatedAsUnmarried⟩ := rfl

-- E3: spouse died in the year; married at death, unmarried at year end.
example : Section7703.evaluate2024 federal2024 .spouseDiedDuringYear widowedFacts =
    .determined ⟨some .timeOfSpouseDeath, .married⟩ := rfl

-- E5: the spouse died after the year closed. The rule takes no death date, so this
-- call shape is the same as "no spouse death during the year".
example : Section7703.evaluate2024 federal2024 .noSpouseDeathDuringYear
    (fun _ => .marriedWithoutQualifyingDecree) =
    .determined ⟨some .yearClose, .married⟩ := rfl

-- E6: moved out in March 2024 with no decree. A physical move alone is not a decree,
-- so the call matches E1.
example : Section7703.evaluate2024 federal2024 .noSpouseDeathDuringYear
    (fun _ => .marriedWithoutQualifyingDecree) =
    .determined ⟨some .yearClose, .married⟩ := rfl

-- E7: never married.
example : Section7703.evaluate2024 federal2024 .noSpouseDeathDuringYear (fun _ => .unmarried) =
    .determined ⟨some .yearClose, .treatedAsUnmarried⟩ := rfl

-- E9: no spouse death, and the relationship evidence is missing.
example : Section7703.evaluate2024 federal2024 .noSpouseDeathDuringYear (fun _ => .unresolved) =
    .unresolved "relationship at the selected time" := rfl

-- E10: the same facts for calendar 2025 are outside the 2024 scope.
example : Section7703.evaluate2024 ⟨some .usFederal, some (.calendarYear 2025)⟩
    .noSpouseDeathDuringYear (fun _ => .marriedWithoutQualifyingDecree) =
    .outsideScope "taxable period" := rfl

-- E11: a state jurisdiction is outside the federal rule.
example : Section7703.evaluate2024 ⟨some (.other "US-XX"), some (.calendarYear 2024)⟩
    .noSpouseDeathDuringYear (fun _ => .marriedWithoutQualifyingDecree) =
    .outsideScope "jurisdiction" := rfl

-- E12: no jurisdiction given.
example : Section7703.evaluate2024 ⟨none, some (.calendarYear 2024)⟩
    .noSpouseDeathDuringYear (fun _ => .marriedWithoutQualifyingDecree) =
    .unresolved "jurisdiction" := rfl

end CraneQTests.Evaluate2024
