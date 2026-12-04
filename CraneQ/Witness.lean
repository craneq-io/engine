import CraneQ.US.IRC.Section7703
import CraneQ.US.IRC.Section63
import CraneQ.US.IRC.Section1001
import CraneQ.US.IRC.PropertyBasis
import CraneQ.US.Forms.Form8949

/-!
# Pure `graphula.witness/v1` Witness Evaluator and RFC 8259 JSONL Codec

Zero external Lean dependencies (`Init` + `CraneQ` only), zero IO, and fully
total so compile-time examples in `CraneQWitnessTests` verify JSON parsing, strict
float rejection, unit discipline, context gating, and rule dispatch by `rfl`.
-/

namespace CraneQ.Witness

open CraneQ
open CraneQ.US.IRC
open CraneQ.US.Forms

def witnessSchemaV1 : String := "graphula.witness/v1"

structure WitnessRequest where
  id : String
  rule : String
  context : List (String × Option String) := []
  circumstances : List (String × Option String) := []
  params : List (String × Option String) := []
  unit : String
  deriving Repr, DecidableEq

inductive WitnessOutcome where
  | determinedInt (value : Int)
  | determinedNat (value : Nat)
  | determinedSym (sym : String)
  | unresolved (missing : String)
  | outsideScope (boundary : String)
  deriving Repr, DecidableEq

structure WitnessResponse where
  id : String
  rule : String
  unit : String
  outcome : WitnessOutcome
  sourceRevision : Option String
  citations : List String
  deriving Repr, DecidableEq

/-! ## Pure character, number, and lookup utilities -/

private def isJsonWs (c : Char) : Bool :=
  c == ' ' || c == '\t' || c == '\n' || c == '\r'

private def skipWs : List Char → List Char
  | c :: cs => if isJsonWs c then skipWs cs else c :: cs
  | [] => []

private def trimWs (cs : List Char) : List Char :=
  (skipWs (skipWs cs).reverse).reverse

def isBlankLine (s : String) : Bool :=
  (skipWs s.toList).isEmpty

private def digitVal? : Char → Option Nat
  | '0' => some 0 | '1' => some 1 | '2' => some 2 | '3' => some 3 | '4' => some 4
  | '5' => some 5 | '6' => some 6 | '7' => some 7 | '8' => some 8 | '9' => some 9
  | _ => none

private def hexVal? : Char → Option Nat
  | '0' => some 0 | '1' => some 1 | '2' => some 2 | '3' => some 3 | '4' => some 4
  | '5' => some 5 | '6' => some 6 | '7' => some 7 | '8' => some 8 | '9' => some 9
  | 'a' | 'A' => some 10 | 'b' | 'B' => some 11 | 'c' | 'C' => some 12
  | 'd' | 'D' => some 13 | 'e' | 'E' => some 14 | 'f' | 'F' => some 15
  | _ => none

private def digitChar : Nat → Char
  | 0 => '0' | 1 => '1' | 2 => '2' | 3 => '3' | 4 => '4'
  | 5 => '5' | 6 => '6' | 7 => '7' | 8 => '8' | _ => '9'

private def hexChar (n : Nat) : Char :=
  match n % 16 with
  | 0 => '0' | 1 => '1' | 2 => '2' | 3 => '3' | 4 => '4'
  | 5 => '5' | 6 => '6' | 7 => '7' | 8 => '8' | 9 => '9'
  | 10 => 'a' | 11 => 'b' | 12 => 'c' | 13 => 'd' | 14 => 'e' | _ => 'f'

private def natToCharsAux : Nat → Nat → List Char → List Char
  | 0, _, acc => acc
  | fuel + 1, n, acc =>
    let acc' := digitChar (n % 10) :: acc
    if n < 10 then acc' else natToCharsAux fuel (n / 10) acc'

private def natToString (n : Nat) : String :=
  String.ofList (natToCharsAux (n + 1) n [])

private def intToString : Int → String
  | Int.ofNat n => natToString n
  | Int.negSucc n => "-" ++ natToString (n + 1)

private def signedInt (neg : Bool) (n : Nat) : Int :=
  if neg && n != 0 then Int.negSucc (n - 1) else Int.ofNat n

private def spanDigits : List Char → List Char → (List Char × List Char)
  | c :: cs, acc =>
    match digitVal? c with
    | some _ => spanDigits cs (c :: acc)
    | none => (acc.reverse, c :: cs)
  | [], acc => (acc.reverse, [])

private def parseDigitsNat : List Char → Nat → Nat
  | c :: cs, acc =>
    match digitVal? c with
    | some d => parseDigitsNat cs (acc * 10 + d)
    | none => acc
  | [], acc => acc

private def parseAllDigitsAux : List Char → Nat → Option Nat
  | [], acc => some acc
  | c :: cs, acc =>
    match digitVal? c with
    | some d => parseAllDigitsAux cs (acc * 10 + d)
    | none => none

private def parseAllDigits : List Char → Option Nat
  | [] => none
  | c :: cs =>
    match digitVal? c with
    | some d => parseAllDigitsAux cs d
    | none => none

private def allZeros : List Char → Bool
  | [] => true
  | c :: cs => if c == '0' then allZeros cs else false

private def splitFirstAux (sep : Char) : List Char → List Char → Option (List Char × List Char)
  | [], _ => none
  | c :: cs, acc =>
    if c == sep then some (acc.reverse, cs)
    else splitFirstAux sep cs (c :: acc)

private def splitFirst (sep : Char) (cs : List Char) : Option (List Char × List Char) :=
  splitFirstAux sep cs []

private def stripPrefix : List Char → List Char → Option (List Char)
  | [], cs => some cs
  | p :: ps, c :: cs => if p == c then stripPrefix ps cs else none
  | _ :: _, [] => none

private def lookupField {α : Type} (key : String) : List (String × α) → Option α
  | [] => none
  | (k, v) :: rest => if k == key then some v else lookupField key rest

private def lookupOptStr (key : String) (fields : List (String × Option String)) : Option String :=
  match lookupField key fields with
  | some (some v) => some v
  | _ => none

private def hasKey {α : Type} (key : String) : List (String × α) → Bool
  | [] => false
  | (k, _) :: rest => if k == key then true else hasKey key rest

/-! ## Exact rational-string to `Int` / `Nat` parsing -/

/-- Parse an exact integer, decimal, or fraction string into an `Int`.
Accepts exact integer forms (`"10000"`, `"10000.00"`, `"20000/2"`, `"-5"`, `"-0"`).
Fails closed on non-integer rationals, zero denominators, or malformed syntax. -/
def parseExactInt (raw : String) : Except String Int :=
  let cs := trimWs raw.toList
  let (neg, body) :=
    match cs with
    | '-' :: rest => (true, rest)
    | '+' :: rest => (false, rest)
    | _ => (false, cs)
  match body with
  | [] => .error "invalid rational amount"
  | _ =>
    match splitFirst '/' body with
    | some (numCs, denRaw) =>
      let (denNeg, denCs) :=
        match denRaw with
        | '-' :: rest => (true, rest)
        | '+' :: rest => (false, rest)
        | _ => (false, denRaw)
      match parseAllDigits numCs, parseAllDigits denCs with
      | some num, some den =>
        if den == 0 then
          .error "invalid rational amount"
        else if num % den != 0 then
          .error "non-integer amount"
        else
          .ok (signedInt (neg != denNeg) (num / den))
      | _, _ => .error "invalid rational amount"
    | none =>
      match splitFirst '.' body with
      | some (intCs, fracCs) =>
        match parseAllDigits intCs, parseAllDigits fracCs with
        | some n, some _ =>
          if allZeros fracCs then
            .ok (signedInt neg n)
          else
            .error "non-integer amount"
        | _, _ => .error "invalid rational amount"
      | none =>
        match parseAllDigits body with
        | some n => .ok (signedInt neg n)
        | none => .error "invalid rational amount"

/-- Parse an exact rational string into a non-negative `Nat`, failing closed on
non-integer, negative, or malformed inputs. -/
def parseExactNat (raw : String) : Except String Nat :=
  match parseExactInt raw with
  | .error e => .error e
  | .ok (Int.ofNat n) => .ok n
  | .ok (Int.negSucc _) => .error "negative amount"

private def parseParamNat (key : String) (params : List (String × Option String)) :
    Except String (Option Nat) :=
  match lookupOptStr key params with
  | none => .ok none
  | some raw =>
    match parseExactNat raw with
    | .error e => .error e
    | .ok n => .ok (some n)

private def parseParamInt (key : String) (params : List (String × Option String)) :
    Except String (Option Int) :=
  match lookupOptStr key params with
  | none => .ok none
  | some raw =>
    match parseExactInt raw with
    | .error e => .error e
    | .ok i => .ok (some i)

/-! ## Context and statutory rule dispatch -/

private def parseContext (fields : List (String × Option String)) : Context :=
  let jurisdiction : Option Jurisdiction :=
    match lookupOptStr "jurisdiction" fields with
    | none => none
    | some raw =>
      if isBlankLine raw then none
      else if raw == "usFederal" then some .usFederal
      else some (.other raw)
  let period : Option TaxPeriod :=
    match lookupOptStr "period" fields with
    | none => none
    | some raw =>
      if isBlankLine raw then none
      else
        match stripPrefix "calendarYear:".toList raw.toList with
        | some (c :: rest) =>
          if c != '0' && rest.length == 3 then
            match parseAllDigits (c :: rest) with
            | some y => some (.calendarYear y)
            | none => some .otherPeriod
          else
            some .otherPeriod
        | _ => some .otherPeriod
  ⟨jurisdiction, period⟩

private def scopeCitations (scope : RuleScope) : List String :=
  scope.primarySource.citation :: scope.supportingSources.map (fun s => s.citation)

private def mkResponse (req : WitnessRequest) (canonicalUnit : String)
    (scope : RuleScope) (outcome : WitnessOutcome) : WitnessResponse :=
  { id := req.id
    rule := req.rule
    unit := canonicalUnit
    outcome := outcome
    sourceRevision := some scope.primarySource.revision
    citations := scopeCitations scope }

private def liftIntOutcome : Outcome Int → WitnessOutcome
  | .determined v => .determinedInt v
  | .unresolved why => .unresolved why
  | .outsideScope why => .outsideScope why

private def liftNatOutcome : Outcome Nat → WitnessOutcome
  | .determined v => .determinedNat v
  | .unresolved why => .unresolved why
  | .outsideScope why => .outsideScope why

private def evalWithUnit (req : WitnessRequest) (canonicalUnit : String)
    (scope : RuleScope) (run : Context → WitnessOutcome) : WitnessResponse :=
  if req.unit != canonicalUnit then
    mkResponse req canonicalUnit scope (.outsideScope "unit mismatch")
  else
    let ctx := parseContext req.context
    let gated : Outcome WitnessOutcome := scope.evaluate ctx fun _ => .determined (run ctx)
    let outcome : WitnessOutcome :=
      match gated with
      | .determined o => o
      | .unresolved why => .unresolved why
      | .outsideScope why => .outsideScope why
    mkResponse req canonicalUnit scope outcome

private def parseBasisFacts (req : WitnessRequest) : Except String PropertyBasis.BasisFacts :=
  match lookupOptStr "basis_mode" req.circumstances with
  | none | some "unclassified" => .ok .unclassified
  | some "special_treatment" => .ok .specialTreatment
  | some "ordinary_purchase" =>
    match parseParamNat "purchase_cost" req.params with
    | .error e => .error e
    | .ok none => .ok (.ordinaryPurchase none none)
    | .ok (some cost) =>
      match parseParamNat "capital_additions" req.params with
      | .error e => .error e
      | .ok additions => .ok (.ordinaryPurchase (some cost) additions)
  | some "outright_gift" =>
    match parseParamNat "carryover_basis" req.params with
    | .error e => .error e
    | .ok none => .ok (.outrightGift none none)
    | .ok (some carry) =>
      match parseParamNat "gift_fmv" req.params with
      | .error e => .error e
      | .ok fmv => .ok (.outrightGift (some carry) fmv)
  | some other => .error ("unsupported basis_mode: " ++ other)

private def evalPropertyBasisRealized2024 (req : WitnessRequest) : WitnessResponse :=
  evalWithUnit req "usd_cents" PropertyBasis.scope2024 fun ctx =>
    match parseBasisFacts req with
    | .error e => .outsideScope e
    | .ok facts =>
      match PropertyBasis.adjusted2024 ctx facts with
      | .unresolved why => .unresolved why
      | .outsideScope why => .outsideScope why
      | .determined _ =>
        match parseParamNat "proceeds" req.params with
        | .error e => .outsideScope e
        | .ok proceeds => liftIntOutcome (PropertyBasis.realized2024 ctx proceeds facts)

private def evalPropertyBasisAdjusted2024 (req : WitnessRequest) (gainSide : Bool) : WitnessResponse :=
  evalWithUnit req "usd_cents" PropertyBasis.scope2024 fun ctx =>
    match parseBasisFacts req with
    | .error e => .outsideScope e
    | .ok facts =>
      match PropertyBasis.adjusted2024 ctx facts with
      | .determined b => .determinedNat (if gainSide then b.gainCents else b.lossCents)
      | .unresolved why => .unresolved why
      | .outsideScope why => .outsideScope why

private def parseDeductionCase (req : WitnessRequest) :
    Except String (Option Section63.DeductionCase) :=
  match lookupOptStr "deduction_case" req.circumstances with
  | none => .ok none
  | some "ordinary" => .ok (some .ordinary)
  | some "special_treatment" => .ok (some .specialTreatment)
  | some other => .error ("unsupported deduction_case: " ++ other)

private def parseFilingCategory (req : WitnessRequest) :
    Except String (Option Section63.BasicCategory) :=
  match lookupOptStr "filing_category" req.circumstances with
  | none => .ok none
  | some "joint_return" => .ok (some .jointReturn)
  | some "qualifying_surviving_spouse" => .ok (some .qualifyingSurvivingSpouse)
  | some "head_of_household" => .ok (some .headOfHousehold)
  | some "other" => .ok (some .other)
  | some other => .error ("unsupported filing_category: " ++ other)

private def evalSection63Basic2024 (req : WitnessRequest) : WitnessResponse :=
  evalWithUnit req "usd" Section63.scope2024 fun ctx =>
    match parseDeductionCase req with
    | .error e => .outsideScope e
    | .ok (some .specialTreatment) =>
      liftNatOutcome (Section63.basic2024 ctx (some .specialTreatment) none)
    | .ok eligibility =>
      match parseFilingCategory req with
      | .error e => .outsideScope e
      | .ok category => liftNatOutcome (Section63.basic2024 ctx eligibility category)

private def evalSection63Standard2024 (req : WitnessRequest) : WitnessResponse :=
  evalWithUnit req "usd" Section63.scope2024 fun ctx =>
    match parseDeductionCase req with
    | .error e => .outsideScope e
    | .ok (some .specialTreatment) =>
      liftNatOutcome (Section63.standard2024 ctx (some .specialTreatment) none none)
    | .ok eligibility =>
      match parseFilingCategory req with
      | .error e => .outsideScope e
      | .ok category =>
        match Section63.basic2024 ctx eligibility category with
        | .unresolved why => .unresolved why
        | .outsideScope why => .outsideScope why
        | .determined _ =>
          match parseParamNat "additional_deduction" req.params with
          | .error e => .outsideScope e
          | .ok additional =>
            liftNatOutcome (Section63.standard2024 ctx eligibility category additional)

private def evalSection1001Realized2024 (req : WitnessRequest) : WitnessResponse :=
  evalWithUnit req "usd_cents" Section1001.scope2024 fun ctx =>
    match lookupOptStr "basis_evidence" req.circumstances with
    | some "different_gain_and_loss_bases" =>
      liftIntOutcome (Section1001.realized2024 ctx none .differentGainAndLossBases)
    | some "unresolved" =>
      match parseParamNat "amount_realized" req.params with
      | .error e => .outsideScope e
      | .ok amt => liftIntOutcome (Section1001.realized2024 ctx amt .unresolved)
    | none | some "common" =>
      match parseParamNat "adjusted_basis" req.params with
      | .error e => .outsideScope e
      | .ok adj =>
        match parseParamNat "amount_realized" req.params with
        | .error e => .outsideScope e
        | .ok amt =>
          let basis : Section1001.BasisEvidence :=
            match adj with
            | some c => .common c
            | none => .unresolved
          liftIntOutcome (Section1001.realized2024 ctx amt basis)
    | some other => .outsideScope ("unsupported basis_evidence: " ++ other)

private def evalForm8949ColumnH2024 (req : WitnessRequest) : WitnessResponse :=
  evalWithUnit req "usd" Form8949.scope2024 fun ctx =>
    match parseParamNat "proceeds" req.params with
    | .error e => .outsideScope e
    | .ok proceeds =>
      match parseParamNat "basis" req.params with
      | .error e => .outsideScope e
      | .ok basis =>
        match parseParamInt "adjustment" req.params with
        | .error e => .outsideScope e
        | .ok adjustment =>
          liftIntOutcome (Form8949.columnH2024 ctx proceeds basis adjustment)

private def parseRelationshipStr (raw : Option String) : Except String Section7703.Relationship :=
  match raw with
  | none | some "unresolved" => .ok .unresolved
  | some "unmarried" => .ok .unmarried
  | some "married_without_qualifying_decree" => .ok .marriedWithoutQualifyingDecree
  | some "legally_separated_under_qualifying_decree" =>
    .ok .legallySeparatedUnderQualifyingDecree
  | some other => .error ("unsupported relationship: " ++ other)

private def lookupRelationship (specific : String) (circ : List (String × Option String)) :
    Option String :=
  match lookupOptStr specific circ with
  | some v => some v
  | none => lookupOptStr "relationship" circ

private def formatAssessmentSym (a : Section7703.Assessment) : WitnessOutcome :=
  match a.time, a.finding with
  | some .yearClose, .married => .determinedSym "year_close:married"
  | some .yearClose, .treatedAsUnmarried => .determinedSym "year_close:treated_as_unmarried"
  | some .timeOfSpouseDeath, .married => .determinedSym "time_of_spouse_death:married"
  | some .timeOfSpouseDeath, .treatedAsUnmarried =>
    .determinedSym "time_of_spouse_death:treated_as_unmarried"
  | none, _ => .unresolved "spousal death timeline"
  | some _, .unresolved => .unresolved "relationship at the selected time"

private def evalSection7703Evaluate2024 (req : WitnessRequest) : WitnessResponse :=
  evalWithUnit req "sym" Section7703.scope2024 fun ctx =>
    let deathRes : Except String Section7703.DeathEvidence :=
      match lookupOptStr "death_evidence" req.circumstances with
      | none | some "unresolved" => .ok .unresolved
      | some "no_spouse_death_during_year" => .ok .noSpouseDeathDuringYear
      | some "spouse_died_during_year" => .ok .spouseDiedDuringYear
      | some other => .error ("unsupported death_evidence: " ++ other)
    match deathRes with
    | .error e => .outsideScope e
    | .ok death =>
      match Section7703.assessmentTime death with
      | none =>
        match Section7703.evaluate2024 ctx death (fun _ => .unresolved) with
        | .determined a => formatAssessmentSym a
        | .unresolved why => .unresolved why
        | .outsideScope why => .outsideScope why
      | some .yearClose =>
        match parseRelationshipStr (lookupRelationship "relationship_at_year_close" req.circumstances) with
        | .error e => .outsideScope e
        | .ok rel =>
          match Section7703.evaluate2024 ctx death (fun _ => rel) with
          | .determined a => formatAssessmentSym a
          | .unresolved why => .unresolved why
          | .outsideScope why => .outsideScope why
      | some .timeOfSpouseDeath =>
        match parseRelationshipStr (lookupRelationship "relationship_at_spouse_death" req.circumstances) with
        | .error e => .outsideScope e
        | .ok rel =>
          match Section7703.evaluate2024 ctx death (fun _ => rel) with
          | .determined a => formatAssessmentSym a
          | .unresolved why => .unresolved why
          | .outsideScope why => .outsideScope why

def evalWitness (req : WitnessRequest) : WitnessResponse :=
  match req.rule with
  | "us.irc.property_basis.realized2024" => evalPropertyBasisRealized2024 req
  | "us.irc.property_basis.adjusted_gain2024" => evalPropertyBasisAdjusted2024 req true
  | "us.irc.property_basis.adjusted_loss2024" => evalPropertyBasisAdjusted2024 req false
  | "us.irc.section63.basic2024" => evalSection63Basic2024 req
  | "us.irc.section63.standard2024" => evalSection63Standard2024 req
  | "us.irc.section1001.realized2024" => evalSection1001Realized2024 req
  | "us.forms.form8949.column_h2024" => evalForm8949ColumnH2024 req
  | "us.irc.section7703.evaluate2024" => evalSection7703Evaluate2024 req
  | other =>
    { id := req.id
      rule := other
      unit := req.unit
      outcome := .outsideScope ("unknown rule " ++ other)
      sourceRevision := none
      citations := [] }

/-! ## Pure-`Init` strict RFC 8259 JSON parser and compact serializer -/

private inductive JVal where
  | null
  | bool (b : Bool)
  | int (n : Int)
  | float (raw : String)
  | str (s : String)
  | arr (items : List JVal)
  | obj (fields : List (String × JVal))

private def parseHex4 : List Char → Except String (Nat × List Char)
  | c1 :: c2 :: c3 :: c4 :: rest =>
    match hexVal? c1, hexVal? c2, hexVal? c3, hexVal? c4 with
    | some d1, some d2, some d3, some d4 =>
      .ok (((d1 * 16 + d2) * 16 + d3) * 16 + d4, rest)
    | _, _, _, _ => .error "invalid hex digits in \\uXXXX escape"
  | _ => .error "truncated \\uXXXX escape"

private def parseStringAux : Nat → List Char → List Char → Except String (String × List Char)
  | 0, _, _ => .error "unterminated JSON string"
  | Nat.succ _, '"' :: rest, acc => .ok (String.ofList acc.reverse, rest)
  | Nat.succ fuel, '\\' :: esc :: rest, acc =>
    match esc with
    | '"'  => parseStringAux fuel rest ('"' :: acc)
    | '\\' => parseStringAux fuel rest ('\\' :: acc)
    | '/'  => parseStringAux fuel rest ('/' :: acc)
    | 'b'  => parseStringAux fuel rest (Char.ofNat 8 :: acc)
    | 'f'  => parseStringAux fuel rest (Char.ofNat 12 :: acc)
    | 'n'  => parseStringAux fuel rest ('\n' :: acc)
    | 'r'  => parseStringAux fuel rest ('\r' :: acc)
    | 't'  => parseStringAux fuel rest ('\t' :: acc)
    | 'u'  =>
      match parseHex4 rest with
      | .error e => .error e
      | .ok (code, rest') =>
        if (0xD800 ≤ code) ∧ (code ≤ 0xDBFF) then
          match rest' with
          | '\\' :: 'u' :: rest'' =>
            match parseHex4 rest'' with
            | .error e => .error e
            | .ok (low, rest''') =>
              if (0xDC00 ≤ low) ∧ (low ≤ 0xDFFF) then
                let cp := 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
                parseStringAux fuel rest''' (Char.ofNat cp :: acc)
              else
                .error "invalid low UTF-16 surrogate"
          | _ => .error "unpaired high UTF-16 surrogate"
        else if (0xDC00 ≤ code) ∧ (code ≤ 0xDFFF) then
          .error "unpaired low UTF-16 surrogate"
        else
          parseStringAux fuel rest' (Char.ofNat code :: acc)
    | _ => .error "invalid escape sequence in JSON string"
  | Nat.succ _, '\\' :: [], _ => .error "unterminated escape sequence in JSON string"
  | Nat.succ fuel, c :: rest, acc =>
    if c.toNat < 32 then
      .error "unescaped control character in JSON string"
    else
      parseStringAux fuel rest (c :: acc)
  | Nat.succ _, [], _ => .error "unterminated JSON string"

private def parseJsonString (strFuel : Nat) : List Char → Except String (String × List Char)
  | '"' :: rest => parseStringAux strFuel rest []
  | _ => .error "expected JSON string"

private def parseJsonNumber (cs : List Char) : Except String (JVal × List Char) :=
  let (neg, rest0) :=
    match cs with
    | '-' :: r => (true, r)
    | r => (false, r)
  let intStep : Except String (List Char × List Char) :=
    match rest0 with
    | '0' :: r =>
      match r with
      | c :: _ =>
        if (digitVal? c).isSome then .error "leading zero in JSON number"
        else .ok (['0'], r)
      | [] => .ok (['0'], [])
    | c :: r =>
      match digitVal? c with
      | some _ =>
        let (more, rest') := spanDigits r []
        .ok (c :: more, rest')
      | none => .error "invalid JSON number"
    | [] => .error "invalid JSON number"
  match intStep with
  | .error e => .error e
  | .ok (intChars, rest1) =>
    let fracStep : Except String (Bool × List Char × List Char) :=
      match rest1 with
      | '.' :: r =>
        let (ds, rest') := spanDigits r []
        if ds.isEmpty then .error "expected digit after decimal point"
        else .ok (true, '.' :: ds, rest')
      | _ => .ok (false, [], rest1)
    match fracStep with
    | .error e => .error e
    | .ok (hasFrac, fracChars, rest2) =>
      let expStep : Except String (Bool × List Char × List Char) :=
        match rest2 with
        | c :: r =>
          if c == 'e' || c == 'E' then
            let (signChars, r1) :=
              match r with
              | '+' :: r' => (['+'], r')
              | '-' :: r' => (['-'], r')
              | _ => ([], r)
            let (ds, rest') := spanDigits r1 []
            if ds.isEmpty then .error "expected digit in exponent"
            else .ok (true, (c :: signChars) ++ ds, rest')
          else
            .ok (false, [], rest2)
        | [] => .ok (false, [], [])
      match expStep with
      | .error e => .error e
      | .ok (hasExp, expChars, rest3) =>
        if hasFrac || hasExp then
          let signPrefix := if neg then ['-'] else []
          .ok (.float (String.ofList (signPrefix ++ intChars ++ fracChars ++ expChars)), rest3)
        else
          let n := parseDigitsNat intChars 0
          .ok (.int (signedInt neg n), rest3)

private def parseArrElems (step : List Char → Except String (JVal × List Char)) :
    Nat → List Char → List JVal → Except String (List JVal × List Char)
  | 0, _, _ => .error "JSON array exceeded parser budget"
  | fuel + 1, cs, acc =>
    match step cs with
    | .error e => .error e
    | .ok (v, rest) =>
      let acc' := v :: acc
      match skipWs rest with
      | ',' :: rest' => parseArrElems step fuel (skipWs rest') acc'
      | ']' :: rest' => .ok (acc'.reverse, rest')
      | _ => .error "expected ',' or ']' in JSON array"

private def parseObjFields (strFuel : Nat) (step : List Char → Except String (JVal × List Char)) :
    Nat → List Char → List (String × JVal) → Except String (List (String × JVal) × List Char)
  | 0, _, _ => .error "JSON object exceeded parser budget"
  | fuel + 1, cs, acc =>
    match parseJsonString strFuel cs with
    | .error e => .error e
    | .ok (k, rest1) =>
      if hasKey k acc then
        .error ("duplicate JSON object key: " ++ k)
      else
        match skipWs rest1 with
        | ':' :: rest2 =>
          match step (skipWs rest2) with
          | .error e => .error e
          | .ok (v, rest3) =>
            let acc' := (k, v) :: acc
            match skipWs rest3 with
            | ',' :: rest4 => parseObjFields strFuel step fuel (skipWs rest4) acc'
            | '}' :: rest4 => .ok (acc'.reverse, rest4)
            | _ => .error "expected ',' or '}' in JSON object"
        | _ => .error "expected ':' after JSON object key"

private def parseJsonVal (charFuel : Nat) : Nat → List Char → Except String (JVal × List Char)
  | 0, _ => .error "JSON nesting depth exceeded"
  | fuel + 1, cs =>
    match skipWs cs with
    | 'n' :: 'u' :: 'l' :: 'l' :: rest => .ok (.null, rest)
    | 't' :: 'r' :: 'u' :: 'e' :: rest => .ok (.bool true, rest)
    | 'f' :: 'a' :: 'l' :: 's' :: 'e' :: rest => .ok (.bool false, rest)
    | '"' :: rest =>
      match parseJsonString charFuel ('"' :: rest) with
      | .error e => .error e
      | .ok (s, r) => .ok (.str s, r)
    | '[' :: rest =>
      let r := skipWs rest
      match r with
      | ']' :: rest' => .ok (.arr [], rest')
      | _ =>
        match parseArrElems (fun cs' => parseJsonVal charFuel fuel cs') charFuel r [] with
        | .error e => .error e
        | .ok (items, rest') => .ok (.arr items, rest')
    | '{' :: rest =>
      let r := skipWs rest
      match r with
      | '}' :: rest' => .ok (.obj [], rest')
      | _ =>
        match parseObjFields charFuel (fun cs' => parseJsonVal charFuel fuel cs') charFuel r [] with
        | .error e => .error e
        | .ok (fields, rest') => .ok (.obj fields, rest')
    | c :: rest =>
      if c == '-' || (digitVal? c).isSome then
        parseJsonNumber (c :: rest)
      else
        .error "unexpected character in JSON input"
    | [] => .error "unexpected end of JSON input"

private def parseJson (input : String) : Except String JVal :=
  let cs := input.toList
  match parseJsonVal (cs.length + 1) 64 cs with
  | .error e => .error e
  | .ok (val, rest) =>
    match skipWs rest with
    | [] => .ok val
    | _ => .error "trailing data after JSON document"

private def hasFloatList (check : JVal → Bool) : List JVal → Bool
  | [] => false
  | v :: vs => check v || hasFloatList check vs

private def hasFloatFields (check : JVal → Bool) : List (String × JVal) → Bool
  | [] => false
  | (_, v) :: fs => check v || hasFloatFields check fs

private def hasFloatVal : Nat → JVal → Bool
  | 0, _ => false
  | _ + 1, .float _ => true
  | fuel + 1, .arr vs => hasFloatList (hasFloatVal fuel) vs
  | fuel + 1, .obj fs => hasFloatFields (hasFloatVal fuel) fs
  | _ + 1, _ => false

private def decodeOptStrEntries (sectionName : String) (rejectFloatMsg : Bool) :
    List (String × JVal) → Except String (List (String × Option String))
  | [] => .ok []
  | (k, v) :: rest =>
    let itemRes : Except String (Option String) :=
      match v with
      | .str s => .ok (some s)
      | .null => .ok none
      | .float _ =>
        if rejectFloatMsg then
          .error ("floating-point JSON numbers are forbidden in " ++ sectionName)
        else
          .error (sectionName ++ " values must be strings or null")
      | _ =>
        if rejectFloatMsg then
          .error (sectionName ++ " values must be exact rational strings or null")
        else
          .error (sectionName ++ " values must be strings or null")
    match itemRes with
    | .error e => .error e
    | .ok optV =>
      match decodeOptStrEntries sectionName rejectFloatMsg rest with
      | .error e => .error e
      | .ok tail => .ok ((k, optV) :: tail)

private def decodeOptionalMap (name : String) (rejectFloatMsg : Bool)
    (fields : List (String × JVal)) : Except String (List (String × Option String)) :=
  match lookupField name fields with
  | none => .ok []
  | some (.obj entries) => decodeOptStrEntries name rejectFloatMsg entries
  | some _ => .error ("field '" ++ name ++ "' must be a JSON object")

private def requireNonBlankString (name : String) (fields : List (String × JVal)) :
    Except String String :=
  match lookupField name fields with
  | some (.str s) =>
    if isBlankLine s then .error ("missing non-empty string field '" ++ name ++ "'")
    else .ok s
  | _ => .error ("missing non-empty string field '" ++ name ++ "'")

def decodeRequest (line : String) : Except String WitnessRequest :=
  match parseJson line with
  | .error e => .error e
  | .ok (.obj fields) =>
    match lookupField "schema" fields with
    | some (.str s) =>
      if s != witnessSchemaV1 then
        .error ("unsupported schema: " ++ s)
      else
        match requireNonBlankString "id" fields with
        | .error e => .error e
        | .ok id =>
          match requireNonBlankString "rule" fields with
          | .error e => .error e
          | .ok rule =>
            match requireNonBlankString "unit" fields with
            | .error e => .error e
            | .ok unit =>
              match decodeOptionalMap "context" false fields with
              | .error e => .error e
              | .ok context =>
                match decodeOptionalMap "circumstances" false fields with
                | .error e => .error e
                | .ok circumstances =>
                  match decodeOptionalMap "params" true fields with
                  | .error e => .error e
                  | .ok params =>
                    if hasFloatFields (hasFloatVal 64) fields then
                      .error "floating-point JSON numbers are forbidden"
                    else
                      .ok { id := id
                            rule := rule
                            context := context
                            circumstances := circumstances
                            params := params
                            unit := unit }
    | _ => .error "missing string field 'schema'"
  | .ok _ => .error "witness request must be a JSON object"

private def escapeChar (c : Char) : List Char :=
  match c with
  | '"'  => ['\\', '"']
  | '\\' => ['\\', '\\']
  | '\n' => ['\\', 'n']
  | '\r' => ['\\', 'r']
  | '\t' => ['\\', 't']
  | _ =>
    let n := c.toNat
    if n == 8 then ['\\', 'b']
    else if n == 12 then ['\\', 'f']
    else if n < 32 then ['\\', 'u', '0', '0', hexChar (n / 16), hexChar (n % 16)]
    else [c]

private def escapeChars : List Char → List Char
  | [] => []
  | c :: cs => escapeChar c ++ escapeChars cs

private def quoteJson (s : String) : String :=
  String.ofList ('"' :: (escapeChars s.toList ++ ['"']))

private def joinStrings (sep : String) : List String → String
  | [] => ""
  | [x] => x
  | x :: xs => x ++ sep ++ joinStrings sep xs

private def encodeStringArray (xs : List String) : String :=
  "[" ++ joinStrings "," (xs.map quoteJson) ++ "]"

private def encodeOutcome : WitnessOutcome → String
  | .determinedInt v =>
    "{\"status\":\"determined\",\"value\":" ++ quoteJson (intToString v) ++ "}"
  | .determinedNat v =>
    "{\"status\":\"determined\",\"value\":" ++ quoteJson (natToString v) ++ "}"
  | .determinedSym s =>
    "{\"status\":\"determined\",\"sym\":" ++ quoteJson s ++ "}"
  | .unresolved m =>
    "{\"status\":\"unresolved\",\"missing\":" ++ quoteJson m ++ "}"
  | .outsideScope b =>
    "{\"status\":\"outsideScope\",\"boundary\":" ++ quoteJson b ++ "}"

def encodeResponse (resp : WitnessResponse) : String :=
  let revField :=
    match resp.sourceRevision with
    | some r => ",\"source_revision\":" ++ quoteJson r
    | none => ""
  "{"
    ++ "\"schema\":" ++ quoteJson witnessSchemaV1
    ++ ",\"id\":" ++ quoteJson resp.id
    ++ ",\"rule\":" ++ quoteJson resp.rule
    ++ ",\"unit\":" ++ quoteJson resp.unit
    ++ ",\"outcome\":" ++ encodeOutcome resp.outcome
    ++ revField
    ++ ",\"citations\":" ++ encodeStringArray resp.citations
    ++ "}"

def processLine (line : String) : Except String String :=
  match decodeRequest line with
  | .error e => .error e
  | .ok req => .ok (encodeResponse (evalWitness req))

end CraneQ.Witness
