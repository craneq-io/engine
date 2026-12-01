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

# The emitter must cover exactly the public entry points that coverage/rules.json records
# (check-coverage.pl ties that record to the source). A new entry point fails here until it is listed.
grep -o '"entryPoint": "[^"]*"' coverage/rules.json | sed 's/.*: "//; s/"$//' | sort -u > "$work/coverage-entries.txt"
cut -f1 "$work/refs.tsv" | sort -u > "$work/emitted-entries.txt"
cmp -s "$work/coverage-entries.txt" "$work/emitted-entries.txt" || {
    echo 'source refs: entry points in coverage/rules.json and toolchain/SourceRefs.lean differ:' >&2
    diff "$work/coverage-entries.txt" "$work/emitted-entries.txt" >&2 || true
    exit 1
}

git init -q --bare "$work/tax-sources.git"
for revision in $(cut -f4 "$work/refs.tsv" | sort -u); do
    git --git-dir "$work/tax-sources.git" fetch -q --depth 1 https://github.com/craneq-io/tax-sources.git "$revision"
done

python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --readme README.md \
    "$work/refs.tsv" > "$work/resolved-1.tsv"
# Same commit, same inputs: a second run must print the same bytes.
python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --readme README.md \
    "$work/refs.tsv" > "$work/resolved-2.tsv"
cmp "$work/resolved-1.tsv" "$work/resolved-2.tsv"
python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --self-test "$work/refs.tsv"

# End to end: corrupt the first real row's manifest path. The checker must fail and name the entry and path.
awk -F'\t' 'BEGIN { OFS = "\t" } NR == 1 { $5 = "manifests/usc/26/7703/2099.json" } { print }' "$work/refs.tsv" > "$work/broken.tsv"
if python3 -I toolchain/check-source-refs.py --git-dir "$work/tax-sources.git" --readme README.md \
    "$work/broken.tsv" > /dev/null 2> "$work/broken.err"; then
    echo 'source refs: synthetic broken reference was not detected' >&2
    exit 1
fi
grep -q 'FAIL entry=CraneQ.US.IRC.Section7703.evaluate2024 revision=.* manifest=manifests/usc/26/7703/2099.json' "$work/broken.err" || {
    echo 'source refs: failure did not name the entry and path' >&2
    cat "$work/broken.err" >&2
    exit 1
}

cat "$work/resolved-1.tsv"
printf 'source refs: %s resolved, deterministic, self-test passed\n' "$(($(wc -l < "$work/resolved-1.tsv") - 1))"
