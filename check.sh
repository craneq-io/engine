#!/bin/sh
set -eu

cd "$(dirname "$0")"
lake build
perl toolchain/check-coverage.pl
perl toolchain/check-changelog.pl
TMPDIR="$PWD" sh toolchain/check-source-refs.sh
