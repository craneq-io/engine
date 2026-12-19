import CraneQ.Witness

namespace CraneQWitnessTests
open CraneQ.Witness

private def ctx2024 : List (String × Option String) :=
  [("jurisdiction", some "usFederal"), ("period", some "calendarYear:2024")]

private def giftReq (proceeds : Option String) (unit : String := "usd_cents") : WitnessRequest :=
  { id := "g0"
    rule := "us.irc.property_basis.realized2024"
    context := ctx2024
    circumstances := [("basis_mode", some "outright_gift")]
    params := [("carryover_basis", some "10000"), ("gift_fmv", some "8000"), ("proceeds", proceeds)]
    unit := unit }

private def sec63Req (elig cat : Option String) (additional : Option String)
    (unit : String := "usd") : WitnessRequest :=
  { id := "s0"
    rule := "us.irc.section63.standard2024"
    context := ctx2024
    circumstances := [("deduction_case", elig), ("filing_category", cat)]
    params := [("additional_deduction", additional)]
    unit := unit }

-- Exact rational-string parsing accepts exact integers and fails closed otherwise.
example : parseExactNat "10000" = .ok 10000 := rfl
example : parseExactNat "10000.00" = .ok 10000 := rfl
example : parseExactNat "20000/2" = .ok 10000 := rfl
example : parseExactNat "-0" = .ok 0 := rfl
example : parseExactNat "9062.5" = .error "non-integer amount" := rfl
example : parseExactNat "18125/2" = .error "non-integer amount" := rfl
example : parseExactNat "-1" = .error "negative amount" := rfl
example : parseExactNat "10/0" = .error "invalid rational amount" := rfl
example : parseExactInt "-5" = .ok (-5) := rfl
example : parseExactInt "-10/2" = .ok (-5) := rfl

-- Dual-basis gift breakpoints (usd_cents) and exact basis/scope semantics.
example : (evalWitness (giftReq (some "7999"))).outcome = .determinedInt (-1) := rfl
example : (evalWitness (giftReq (some "8000"))).outcome = .determinedInt 0 := rfl
example : (evalWitness (giftReq (some "9000"))).outcome = .determinedInt 0 := rfl
example : (evalWitness (giftReq (some "10000"))).outcome = .determinedInt 0 := rfl
example : (evalWitness (giftReq (some "10001"))).outcome = .determinedInt 1 := rfl
example : (evalWitness (giftReq (some "20000/2"))).outcome = .determinedInt 0 := rfl
example : (evalWitness (giftReq (some "9062.5"))).outcome = .outsideScope "non-integer amount" := rfl
example : (evalWitness (giftReq none)).outcome = .unresolved "amount realized" := rfl

example : (evalWitness {
    id := "p1", rule := "us.irc.property_basis.realized2024", context := ctx2024,
    circumstances := [("basis_mode", some "ordinary_purchase")],
    params := [("purchase_cost", some "10000"), ("capital_additions", some "200"), ("proceeds", some "10000")],
    unit := "usd_cents"
  }).outcome = .determinedInt (-200) := rfl

example : (evalWitness {
    id := "p2", rule := "us.irc.property_basis.realized2024", context := ctx2024,
    circumstances := [("basis_mode", some "outright_gift")],
    params := [("carryover_basis", none), ("gift_fmv", some "8000"), ("proceeds", some "9000")],
    unit := "usd_cents"
  }).outcome = .unresolved "carryover basis" := rfl

example : (evalWitness {
    id := "p3", rule := "us.irc.property_basis.realized2024", context := ctx2024,
    circumstances := [("basis_mode", some "outright_gift")],
    params := [("carryover_basis", some "10000"), ("gift_fmv", none), ("proceeds", some "9000")],
    unit := "usd_cents"
  }).outcome = .unresolved "gift-date fair market value" := rfl

example : (evalWitness {
    id := "p4", rule := "us.irc.property_basis.realized2024", context := ctx2024,
    circumstances := [("basis_mode", some "unclassified")],
    unit := "usd_cents"
  }).outcome = .unresolved "basis treatment" := rfl

example : (evalWitness {
    id := "p5", rule := "us.irc.property_basis.realized2024", context := ctx2024,
    circumstances := [("basis_mode", some "special_treatment")],
    unit := "usd_cents"
  }).outcome = .outsideScope "special basis or adjustment rule" := rfl

example : (evalWitness {
    id := "ag", rule := "us.irc.property_basis.adjusted_gain2024", context := ctx2024,
    circumstances := [("basis_mode", some "outright_gift")],
    params := [("carryover_basis", some "10000"), ("gift_fmv", some "8000")],
    unit := "usd_cents"
  }).outcome = .determinedNat 10000 := rfl

example : (evalWitness {
    id := "al", rule := "us.irc.property_basis.adjusted_loss2024", context := ctx2024,
    circumstances := [("basis_mode", some "outright_gift")],
    params := [("carryover_basis", some "10000"), ("gift_fmv", some "8000")],
    unit := "usd_cents"
  }).outcome = .determinedNat 8000 := rfl

-- Strict unit discipline: echo canonical unit and fail closed on mismatch (zero conversion).
example : (evalWitness (giftReq (some "9000") "usd")).unit = "usd_cents" := rfl
example : (evalWitness (giftReq (some "9000") "usd")).outcome = .outsideScope "unit mismatch" := rfl
example : (evalWitness (sec63Req (some "ordinary") (some "other") (some "0") "usd_cents")).unit = "usd" := rfl
example : (evalWitness (sec63Req (some "ordinary") (some "other") (some "0") "usd_cents")).outcome =
    .outsideScope "unit mismatch" := rfl

-- Strict context gating via RuleScope.evaluate (never defaults empty context).
example : (evalWitness { giftReq (some "9000") with context := [] }).outcome =
    .unresolved "jurisdiction and taxable period" := rfl
example : (evalWitness { giftReq (some "9000") with
    context := [("jurisdiction", some "usFederal"), ("period", some "calendarYear:2025")] }).outcome =
    .outsideScope "taxable period" := rfl
example : (evalWitness { giftReq (some "9000") with
    context := [("jurisdiction", some "US-CA"), ("period", some "calendarYear:2024")] }).outcome =
    .outsideScope "jurisdiction" := rfl

-- Section 63 basic and standard deduction rules (whole-dollar usd).
example : (evalWitness {
    id := "b1", rule := "us.irc.section63.basic2024", context := ctx2024,
    circumstances := [("deduction_case", some "ordinary"), ("filing_category", some "joint_return")],
    unit := "usd"
  }).outcome = .determinedNat 29200 := rfl

example : (evalWitness {
    id := "b2", rule := "us.irc.section63.basic2024", context := ctx2024,
    circumstances := [("deduction_case", some "ordinary"), ("filing_category", some "qualifying_surviving_spouse")],
    unit := "usd"
  }).outcome = .determinedNat 29200 := rfl

example : (evalWitness {
    id := "b3", rule := "us.irc.section63.basic2024", context := ctx2024,
    circumstances := [("deduction_case", some "ordinary"), ("filing_category", some "head_of_household")],
    unit := "usd"
  }).outcome = .determinedNat 21900 := rfl

example : (evalWitness {
    id := "b4", rule := "us.irc.section63.basic2024", context := ctx2024,
    circumstances := [("deduction_case", some "ordinary"), ("filing_category", some "other")],
    unit := "usd"
  }).outcome = .determinedNat 14600 := rfl

example : (evalWitness (sec63Req (some "ordinary") (some "joint_return") (some "1550"))).outcome =
    .determinedNat 30750 := rfl
example : (evalWitness (sec63Req (some "ordinary") (some "other") none)).outcome =
    .unresolved "additional deduction amount" := rfl
example : (evalWitness (sec63Req none (some "other") (some "0"))).outcome =
    .unresolved "ordinary deduction eligibility" := rfl
example : (evalWitness (sec63Req (some "ordinary") none (some "0"))).outcome =
    .unresolved "deduction category" := rfl
example : (evalWitness (sec63Req (some "special_treatment") none none)).outcome =
    .outsideScope "election, limitation, or special treatment" := rfl

-- Section 1001, Form 8949, Section 7703, and unknown rule dispatch.
example : (evalWitness {
    id := "c1", rule := "us.irc.section1001.realized2024", context := ctx2024,
    params := [("amount_realized", some "9999"), ("adjusted_basis", some "10000")],
    unit := "usd_cents"
  }).outcome = .determinedInt (-1) := rfl

example : (evalWitness {
    id := "c2", rule := "us.irc.section1001.realized2024", context := ctx2024,
    circumstances := [("basis_evidence", some "different_gain_and_loss_bases")],
    unit := "usd_cents"
  }).outcome = .outsideScope "different gain and loss bases" := rfl

example : (evalWitness {
    id := "c3", rule := "us.irc.section1001.realized2024", context := ctx2024,
    unit := "usd_cents"
  }).outcome = .unresolved "adjusted basis and amount realized" := rfl

example : (evalWitness {
    id := "f1", rule := "us.forms.form8949.column_h2024", context := ctx2024,
    params := [("proceeds", some "120"), ("basis", some "100"), ("adjustment", some "-5")],
    unit := "usd"
  }).outcome = .determinedInt 15 := rfl

example : (evalWitness {
    id := "f2", rule := "us.forms.form8949.column_h2024", context := ctx2024,
    params := [("proceeds", some "120"), ("basis", some "100"), ("adjustment", none)],
    unit := "usd"
  }).outcome = .unresolved "column (g)" := rfl

example : (evalWitness {
    id := "m1", rule := "us.irc.section7703.evaluate2024", context := ctx2024,
    circumstances := [
      ("death_evidence", some "spouse_died_during_year"),
      ("relationship_at_spouse_death", some "married_without_qualifying_decree"),
      ("relationship_at_year_close", some "unmarried")
    ],
    unit := "sym"
  }).outcome = .determinedSym "time_of_spouse_death:married" := rfl

example : (evalWitness {
    id := "m2", rule := "us.irc.section7703.evaluate2024", context := ctx2024,
    circumstances := [
      ("death_evidence", some "no_spouse_death_during_year"),
      ("relationship", some "legally_separated_under_qualifying_decree")
    ],
    unit := "sym"
  }).outcome = .determinedSym "year_close:treated_as_unmarried" := rfl

example : (evalWitness {
    id := "m3", rule := "us.irc.section7703.evaluate2024", context := ctx2024,
    unit := "sym"
  }).outcome = .unresolved "spousal death timeline" := rfl

example : evalWitness { id := "u0", rule := "us.irc.unknown", unit := "usd" } =
    { id := "u0", rule := "us.irc.unknown", unit := "usd",
      outcome := .outsideScope "unknown rule us.irc.unknown",
      sourceRevision := none, citations := [] } := rfl

example : (evalWitness {
      id := "z0", rule := "us.irc.section63.basic2024", unit := "usd",
      context := [("jurisdiction", some "usFederal"), ("period", some "calendarYear:02024")],
      circumstances := [("deduction_case", some "ordinary"), ("filing_category", some "other")]
    }).outcome = .outsideScope "taxable period" := rfl

-- Strict RFC 8259 JSONL decoding, float rejection, escaping, and round-trip serialization.
-- Lean 4.35 kernel reduction of String.toList / String.ofList is quadratic on long literals;
-- raise maxHeartbeats strictly inside this section so native pod builds stay deterministic.
section
set_option maxHeartbeats 4000000

example : decodeRequest
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"f1\",\"rule\":\"us.irc.section63.standard2024\",\"unit\":\"usd\",\"params\":{\"additional_deduction\":1.5}}" =
    .error "floating-point JSON numbers are forbidden in params" := rfl

example : decodeRequest
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"f2\",\"rule\":\"r\",\"unit\":\"usd\",\"extra\":1.5}" =
    .error "floating-point JSON numbers are forbidden" := rfl

example : decodeRequest
    "{\"schema\":\"wrong/v0\",\"id\":\"s1\",\"rule\":\"r\",\"unit\":\"usd\"}" =
    .error "unsupported schema: wrong/v0" := rfl

example : decodeRequest
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"u1\",\"rule\":\"r\"}" =
    .error "missing non-empty string field 'unit'" := rfl

example : decodeRequest
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"d1\",\"id\":\"d2\",\"rule\":\"r\",\"unit\":\"usd\"}" =
    .error "duplicate JSON object key: id" := rfl

example : decodeRequest
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"e1\",\"rule\":\"r\",\"context\":{\"period\":\"calendarYear:\\u0032\\u0030\\u0032\\u0034\"},\"unit\":\"usd\"}" =
    .ok { id := "e1", rule := "r", context := [("period", some "calendarYear:2024")], unit := "usd" } := rfl

example : encodeResponse
    { id := "q\"\\1", rule := "r", unit := "usd",
      outcome := .determinedSym "ok", sourceRevision := none, citations := [] } =
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"q\\\"\\\\1\",\"rule\":\"r\",\"unit\":\"usd\",\"outcome\":{\"status\":\"determined\",\"sym\":\"ok\"},\"citations\":[]}" := rfl

example : processLine
    "{\"schema\":\"graphula.witness/v1\",\"id\":\"w1\",\"rule\":\"us.irc.section1001.realized2024\",\"context\":{\"jurisdiction\":\"usFederal\",\"period\":\"calendarYear:2024\"},\"params\":{\"amount_realized\":\"9999\",\"adjusted_basis\":\"10000\"},\"unit\":\"usd_cents\"}" =
    .ok "{\"schema\":\"graphula.witness/v1\",\"id\":\"w1\",\"rule\":\"us.irc.section1001.realized2024\",\"unit\":\"usd_cents\",\"outcome\":{\"status\":\"determined\",\"value\":\"-1\"},\"source_revision\":\"31ccc78a86544a02bb2db88c53459c819f6e75af\",\"citations\":[\"26 USC 1001(a), 2024 edition\"]}" := rfl

end

end CraneQWitnessTests
