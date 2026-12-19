import CraneQ.Witness

open CraneQ.Witness

private partial def runLoop (stdin stdout : IO.FS.Stream) : IO UInt32 := do
  let line ← stdin.getLine
  if line == "" then
    stdout.flush
    return 0
  if isBlankLine line then
    runLoop stdin stdout
  else
    match processLine line with
    | .ok out =>
      stdout.putStrLn out
      stdout.flush
      runLoop stdin stdout
    | .error err =>
      stdout.flush
      IO.eprintln ("craneq-witness: " ++ err)
      return 1

def main (args : List String) : IO UInt32 := do
  if !args.isEmpty then
    IO.eprintln "craneq-witness: unexpected arguments (reads graphula.witness/v1 JSONL from stdin)"
    return 2
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  runLoop stdin stdout
