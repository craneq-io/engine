#!/usr/bin/env python3
"""Resolve each SourceRef from toolchain/SourceRefs.lean against craneq-io/tax-sources.

Run as `python3 -I toolchain/check-source-refs.py --git-dir DIR --readme README.md ROWS.tsv`.
DIR is a bare repository that already holds the pinned revisions. The check fails when a
manifest is missing at its revision, when no object in it names the artifact with a SHA-256,
or when the README's tax-sources links disagree with the revisions the code cites.
`--self-test` instead checks that deliberately broken references are reported.
"""

import argparse
import json
import re
import subprocess
import sys

COLUMNS = ("entry", "scope", "role", "revision", "manifest", "artifact", "citation")
ID_KEYS = ("granule_id", "file", "url")
HEX64 = re.compile(r"^[0-9a-f]{64}$")
README_REVISION = re.compile(r"craneq-io/tax-sources/(?:blob|tree)/([0-9a-f]{40})")

# Control, wrong manifest path, wrong artifact name. The control must resolve; the others must not.
SELF_TEST_REVISION = "02fea4bcd27455446b9c1be853d52e18ad8dd860"
SELF_TEST_ROWS = (
    {"entry": "SelfTest.control", "scope": "self-test", "role": "primary",
     "revision": SELF_TEST_REVISION, "manifest": "manifests/usc/26/7703/2024.json",
     "artifact": "USCODE-2024-title26-subtitleF-chap79-sec7703", "citation": "self-test"},
    {"entry": "SelfTest.wrongManifestPath", "scope": "self-test", "role": "primary",
     "revision": SELF_TEST_REVISION, "manifest": "manifests/usc/26/7703/2099.json",
     "artifact": "USCODE-2024-title26-subtitleF-chap79-sec7703", "citation": "self-test"},
    {"entry": "SelfTest.wrongArtifact", "scope": "self-test", "role": "primary",
     "revision": SELF_TEST_REVISION, "manifest": "manifests/usc/26/7703/2024.json",
     "artifact": "USCODE-2024-title26-subtitleF-chap79-sec7704", "citation": "self-test"},
)


def read_rows(path):
    rows = []
    with open(path, encoding="utf-8") as handle:
        for number, line in enumerate(handle, 1):
            line = line.rstrip("\n")
            if not line:
                continue
            fields = line.split("\t")
            if len(fields) != len(COLUMNS):
                raise SystemExit(f"{path}:{number}: expected {len(COLUMNS)} fields, found {len(fields)}")
            rows.append(dict(zip(COLUMNS, fields)))
    return rows


def digests_naming(node, artifact, found):
    """Collect sha256 values of every object that names the artifact under an ID key."""
    if isinstance(node, dict):
        if "sha256" in node and any(node.get(key) == artifact for key in ID_KEYS):
            found.append(node["sha256"])
        for value in node.values():
            digests_naming(value, artifact, found)
    elif isinstance(node, list):
        for value in node:
            digests_naming(value, artifact, found)
    return found


def resolve(row, git_dir):
    """Return (sha256, None) when the reference resolves, else (None, reason)."""
    proc = subprocess.run(
        ["git", "--git-dir", git_dir, "show", f"{row['revision']}:{row['manifest']}"],
        capture_output=True,
    )
    if proc.returncode != 0:
        return None, "manifest not found at this revision"
    try:
        document = json.loads(proc.stdout)
    except ValueError:
        return None, "manifest is not a JSON document"
    digests = sorted(set(digests_naming(document, row["artifact"], [])))
    if not digests:
        return None, "manifest does not name the artifact with a sha256"
    if len(digests) > 1:
        return None, "manifest gives conflicting sha256 values for the artifact"
    if not HEX64.match(digests[0]):
        return None, "sha256 is not 64 lowercase hex characters"
    return digests[0], None


def readme_revisions(path):
    with open(path, encoding="utf-8") as handle:
        return set(README_REVISION.findall(handle.read()))


def sort_key(row):
    return (row["entry"], row["role"], row["revision"], row["manifest"], row["artifact"])


def self_test(git_dir):
    failed = []
    for row in SELF_TEST_ROWS:
        digest, reason = resolve(row, git_dir)
        if row["entry"] == "SelfTest.control":
            if reason:
                print(f"self-test: control failed to resolve: {reason}", file=sys.stderr)
                return 1
        elif reason:
            failed.append(row["entry"])
            print(f"self-test: detected entry={row['entry']} revision={row['revision']} "
                  f"manifest={row['manifest']}: {reason}")
        else:
            print(f"self-test: broken reference resolved: {row['entry']}", file=sys.stderr)
            return 1
    if len(failed) != 2:
        return 1
    print("self-test: control resolved and both broken references were reported")
    return 0


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--git-dir", required=True)
    parser.add_argument("--readme")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("rows")
    args = parser.parse_args()

    if args.self_test:
        return self_test(args.git_dir)

    rows = read_rows(args.rows)
    failures = []
    resolved = []
    for row in rows:
        digest, reason = resolve(row, args.git_dir)
        if reason:
            failures.append(f"FAIL entry={row['entry']} revision={row['revision']} "
                            f"manifest={row['manifest']} artifact={row['artifact']}: {reason}")
        else:
            resolved.append(dict(row, sha256=digest))

    if args.readme:
        cited = {row["revision"] for row in rows}
        linked = readme_revisions(args.readme)
        for revision in sorted(cited - linked):
            failures.append(f"FAIL README does not link tax-sources at cited revision {revision}")
        for revision in sorted(linked - cited):
            failures.append(f"FAIL README links tax-sources at revision {revision}, which no SourceRef cites")

    if failures:
        for failure in failures:
            print(failure, file=sys.stderr)
        print(f"source refs: {len(failures)} failure(s) across {len(rows)} reference(s)", file=sys.stderr)
        return 1

    out = sys.stdout
    out.write("\t".join(("entry", "role", "revision", "manifest", "artifact", "sha256")) + "\n")
    for row in sorted(resolved, key=sort_key):
        out.write("\t".join((row["entry"], row["role"], row["revision"], row["manifest"],
                             row["artifact"], row["sha256"])) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
