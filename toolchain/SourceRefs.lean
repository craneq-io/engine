import CraneQ

/-!
Prints every `SourceRef` reachable from each public entry point's `RuleScope`.
Each line is tab-separated: entry, scope, role, revision, manifest, artifact, citation.
`toolchain/check-source-refs.sh` runs this with `lake env lean --run` and resolves the rows.
-/

open CraneQ

def refRows (entry scopeName : String) (scope : RuleScope) : List String :=
  let row (role : String) (ref : SourceRef) : String :=
    String.intercalate "\t"
      [entry, scopeName, role, ref.revision, ref.manifest, ref.artifact, ref.citation]
  row "primary" scope.primarySource :: scope.supportingSources.map (row "supporting")

def entryScopes : List (String × String × RuleScope) :=
  [ ("CraneQ.US.IRC.Section7703.evaluate2024", "US.IRC.Section7703.scope2024", CraneQ.US.IRC.Section7703.scope2024),
    ("CraneQ.US.IRC.Section63.basic2024", "US.IRC.Section63.scope2024", CraneQ.US.IRC.Section63.scope2024),
    ("CraneQ.US.IRC.Section63.standard2024", "US.IRC.Section63.scope2024", CraneQ.US.IRC.Section63.scope2024),
    ("CraneQ.US.IRC.Section1001.realized2024", "US.IRC.Section1001.scope2024", CraneQ.US.IRC.Section1001.scope2024),
    ("CraneQ.US.IRC.PropertyBasis.adjusted2024", "US.IRC.PropertyBasis.scope2024", CraneQ.US.IRC.PropertyBasis.scope2024),
    ("CraneQ.US.IRC.PropertyBasis.realized2024", "US.IRC.PropertyBasis.scope2024", CraneQ.US.IRC.PropertyBasis.scope2024),
    ("CraneQ.US.Forms.Form8949.columnH2024", "US.Forms.Form8949.scope2024", CraneQ.US.Forms.Form8949.scope2024) ]

def main : IO Unit := do
  for (entry, scopeName, scope) in entryScopes do
    for line in refRows entry scopeName scope do
      IO.println line
