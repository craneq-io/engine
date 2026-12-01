#!/bin/sh
# Resolve every SourceRef reachable from the public rule scopes against craneq-io/tax-sources
# at its pinned revision. Run from a checkout in the native job; native-check.sh calls it after lake build.
set -eu
engine=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$engine"
work=$(mktemp -d "${TMPDIR:-/tmp}/source-refs.XXXXXX")
trap 'rm -rf "$work"' EXIT

lake env lean --run toolchain/SourceRefs.lean > "$work/refs.tsv"
test -s "$work/refs.tsv"

# Every RuleScope defined in the library must reach the emitter.
defined=$(grep -rl 'def scope2024 : RuleScope' CraneQ | wc -l | tr -d ' ')
emitted=$(cut -f2 "$work/refs.tsv" | sort -u | wc -l | tr -d ' ')
test "$defined" = "$emitted" || {
    echo "source refs: $defined RuleScope definitions but $emitted emitted; add the entry point to toolchain/SourceRefs.lean" >&2
    exit 1
}

git init -q --bare "$work/tax-sources.git"
for revision in $(cut -f3 "$work/refs.tsv" | sort -u); do
    git --git-dir "$work/tax-sources.git" fetch -q --depth 1 https://github.com/craneq-io/tax-sources.git "$revision"
done

python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --readme README.md \
    "$work/refs.tsv" > "$work/resolved-1.tsv"
# Same commit, same inputs: a second run must print the same bytes.
python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --readme README.md \
    "$work/refs.tsv" > "$work/resolved-2.tsv"
cmp "$work/resolved-1.tsv" "$work/resolved-2.tsv"
python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --self-test "$work/refs.tsv"

cat "$work/resolved-1.tsv"
printf 'source refs: %s resolved, deterministic, self-test passed\n' "$(($(wc -l < "$work/resolved-1.tsv") - 1))"
