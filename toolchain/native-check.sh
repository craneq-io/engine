#!/bin/sh
# Run from the checked-out engine in a Yureisha native build job.
set -eu
: "${YUREI_BUILD_JOB:?requires a queued build job}" "${K3SM_ROOTFS:?requires a native pod}"
test "$(uname -sm)" = "Darwin arm64"
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
engine=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$engine"
revision=$(git rev-parse --verify HEAD)
# Both tracked content and staging must match the revision named in the receipt.
git diff --quiet "$revision" -- || { echo 'tracked checkout differs from HEAD' >&2; exit 1; }
git diff --cached --quiet "$revision" -- || { echo 'index differs from HEAD' >&2; exit 1; }
git ls-files --error-unmatch toolchain/native-check.sh toolchain/sources.lock toolchain/no-optional-tools.patch \
    toolchain/check-coverage.pl coverage/rules.json >/dev/null
# Fail before the long bootstrap when a public entry point lacks its coverage record.
perl toolchain/check-coverage.pl
test "$(cat lean-toolchain)" = 'leanprover/lean4:v4.35.0'
commit=eb6cafb7290e8bd5f2937522d8d804f58f02bafc
ref=refs/tags/v4.35.0
test "$(git ls-remote --refs https://github.com/leanprover/lean4.git "$ref" | cut -f1)" = "$commit"

jobs=${CRANEQ_BUILD_JOBS:-2}
case "$jobs" in ''|0*|*[!0-9]*) echo 'CRANEQ_BUILD_JOBS must be a positive integer' >&2; exit 1;; esac
export CC=/usr/bin/clang CXX=/usr/bin/clang++

# The toolchain (cmake, pkgconf, openssl, libuv, patched Lean 4) is built from source
# once per key and reused. The key covers the Lean commit, the patch hash, every pinned
# source in sources.lock (cmake, libuv, ...) and the platform. It is built in place in
# a content-addressed directory: libuv and Lean record absolute install paths, so the
# directory cannot be renamed after the build.
#
# A job on an untrusted ref runs in the build queue's isolated profile and must never
# write to the shared cache (ADR 114). The contract with the queue is the variable
# YUREI_BUILD_PROFILE, set on every job to "trusted" or "isolated". The same contract is
# probed from inside a job by toolchain/check-build-profile.sh; the queue side is still
# to ship, so today the variable is unset.
#
# Only an explicit "trusted" uses the shared cache. "isolated" and an unset variable both
# build the toolchain into a throwaway directory removed on exit, so a missing or renamed
# marker costs a rebuild, never a write to the shared cache. Any other value is a queue
# fault and stops the run. This guards honest runs only: the script comes from the ref
# under test, so the queue's isolated profile must also keep the shared cache out of reach.
throwaway=
case "${YUREI_BUILD_PROFILE:-}" in
trusted) ;;
isolated | '')
    throwaway=$(mktemp -d "$engine/.native-toolchain.XXXXXX")
    trap 'rm -rf "${throwaway:?}"' EXIT
    echo "build profile ${YUREI_BUILD_PROFILE:-unset}: toolchain goes to a throwaway directory, shared cache not used" ;;
*) echo "YUREI_BUILD_PROFILE has an unknown value: must be trusted or isolated" >&2; exit 1 ;;
esac
if test -n "$throwaway"; then cache=$throwaway
elif test -n "${CRANEQ_TOOLCHAIN_CACHE:-}"; then cache=$CRANEQ_TOOLCHAIN_CACHE
elif mkdir -p /var/cache/yurei/craneq-toolchain 2>/dev/null; then cache=/var/cache/yurei/craneq-toolchain
else cache=${HOME:?}/.cache/craneq-toolchain; fi
case "$cache" in /?*) ;; *) echo 'CRANEQ_TOOLCHAIN_CACHE must be an absolute path' >&2; exit 1;; esac
patch_hash=$(shasum -a 256 toolchain/no-optional-tools.patch | cut -d' ' -f1)
# The build recipe (every configure and cmake flag) is part of the key, so editing
# build_toolchain below misses the cache.
recipe=$(sed -n '/^build_toolchain() {$/,/^}$/p' toolchain/native-check.sh)
test -n "$recipe" || { echo 'build_toolchain recipe not found' >&2; exit 1; }
recipe_hash=$(printf '%s\n' "$recipe" | shasum -a 256 | cut -d' ' -f1)
key=$(printf 'lean=%s %s\npatch=%s\nrecipe=%s\ncc=%s cxx=%s\nplatform=Darwin-arm64\n%s\n' \
    "$commit" "$ref" "$patch_hash" "$recipe_hash" "$CC" "$CXX" "$(cat toolchain/sources.lock)" |
    shasum -a 256 | cut -c1-32)
tc="$cache/$key"
lock="$cache/$key.lock"
mkdir -p "$cache"

# Hash verification: complete marker, matching key, every installed file matching the
# manifest, and no extra files.
verify_toolchain() {
    test -f "$tc/COMPLETE" && test "$(cat "$tc/KEY" 2>/dev/null)" = "$key" &&
        test -x "$tc/lean-build/stage1/bin/lake" && test -x "$tc/lean-build/stage1/bin/lean" &&
        (cd "$tc" && shasum -a 256 -c --quiet MANIFEST >/dev/null 2>&1) &&
        test "$(cd "$tc" && find prefix lean-build/stage1 -type f | wc -l | tr -d ' ')" = "$(wc -l < "$tc/MANIFEST" | tr -d ' ')"
}

build_toolchain() {
    rm -rf "${tc:?}"
    src="$tc/src"
    prefix="$tc/prefix"
    mkdir -p "$src" "$prefix" "$tc/tmp"
    export TMPDIR="$tc/tmp"
    while read -r name digest url; do
        archive="$src/$name.archive"
        curl --fail --location --silent --show-error --retry 2 "$url" -o "$archive"
        printf '%s  %s\n' "$digest" "$archive" | shasum -a 256 -c -
        mkdir "$src/$name"
        tar -xf "$archive" --strip-components 1 -C "$src/$name"
    done < "$engine/toolchain/sources.lock"
    (cd "$src/cmake" && ./bootstrap --prefix="$prefix" --parallel="$jobs" -- -DCMAKE_USE_OPENSSL=OFF &&
        make -j"$jobs" && make install)
    export PATH="$prefix/bin:$PATH"
    (cd "$src/pkgconf" && ./configure --prefix="$prefix" && make -j"$jobs" && make install)
    (cd "$src/openssl" && ./Configure darwin64-arm64-cc no-shared no-tests --prefix="$prefix" --libdir=lib &&
        make -j"$jobs" && make install_sw)
    # Both bootstrap stages launch Lake with their own rpaths. Point the installed
    # libuv dylib at its verified cache prefix before linking either stage.
    cmake -S "$src/libuv" -B "$src/uv-build" -DCMAKE_INSTALL_PREFIX="$prefix" \
        -DCMAKE_INSTALL_NAME_DIR="$prefix/lib" -DLIBUV_BUILD_TESTS=OFF
    cmake --build "$src/uv-build" --parallel "$jobs"
    cmake --install "$src/uv-build"
    test "$(otool -D "$prefix/lib/libuv.dylib" | tail -n 1)" = "$prefix/lib/libuv.1.dylib"

    export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
    unset PKG_CONFIG_PATH
    (cd "$src/lean4" && patch -p1 < "$engine/toolchain/no-optional-tools.patch")
    cmake -S "$src/lean4" -B "$tc/lean-build" -G 'Unix Makefiles' \
        -DBUILD_AUXILIARY_TOOLS=OFF -DUSE_MIMALLOC=OFF -DUSE_GMP=OFF -DUSE_LAKE_CACHE=OFF \
        -DUSE_GITHASH=OFF -DSTAGE0_USE_GITHASH=OFF \
        -DPKG_CONFIG_EXECUTABLE="$prefix/bin/pkgconf" \
        -DOPENSSL_ROOT_DIR="$prefix" -DSTAGE0_OPENSSL_ROOT_DIR="$prefix"
    cmake --build "$tc/lean-build" --target stage1 --parallel "$jobs"
    # Drop archives and dependency source trees; the Lean tree stays for its build metadata.
    rm -rf "${tc:?}/tmp"
    for d in cmake pkgconf openssl libuv uv-build; do rm -rf "${src:?}/$d"; done
    rm -f "$src"/*.archive
    printf '%s\n' "$key" > "$tc/KEY"
    (cd "$tc" && find prefix lean-build/stage1 -type f | LC_ALL=C sort | while read -r f; do shasum -a 256 "$f"; done > MANIFEST)
    : > "$tc/COMPLETE"
}

held=0
heartbeat=
proof=
release_lock() {
    test -z "$heartbeat" || kill "$heartbeat" 2>/dev/null || true
    heartbeat=
    if test "$held" = 1; then rm -rf "${lock:?}"; held=0; fi
}
cleanup() {
    # A build this run started but did not finish leaves nothing reusable behind.
    if test "$held" = 1 && ! test -f "$tc/COMPLETE"; then rm -rf "${tc:?}"; fi
    release_lock
    test -z "$proof" || rm -rf "${proof:?}"
    test -z "$throwaway" || rm -rf "${throwaway:?}"
}
trap cleanup EXIT
trap 'exit 1' INT TERM

start=$(date +%s)
waited=0
while :; do
    if verify_toolchain; then echo "toolchain cache hit: $key"; break; fi
    # mkdir is atomic: exactly one run per key builds, the others wait.
    if mkdir "$lock" 2>/dev/null; then
        held=1
        ( while :; do touch "$lock/heartbeat"; sleep 30; done ) &
        heartbeat=$!
        # Another run may have finished between the check and the lock.
        if verify_toolchain; then release_lock; echo "toolchain cache hit: $key"; break; fi
        if test -e "$tc"; then echo "cached toolchain failed verification: rebuilding $key"
        else echo "toolchain cache miss: building $key"; fi
        build_toolchain
        release_lock
        break
    fi
    # Another run holds the lock: wait for it; take over if its heartbeat went silent.
    if test -d "$lock" && test -z "$(find "$lock" -mmin -10 2>/dev/null)"; then
        echo "stale toolchain lock for $key; removing" >&2
        rm -rf "${lock:?}"
    fi
    test "$waited" -lt 10800 || { echo "timed out waiting for toolchain build $key" >&2; exit 1; }
    sleep 15; waited=$((waited + 15))
done
echo "toolchain ready in $(( $(date +%s) - start ))s: $tc"

export PATH="$tc/lean-build/stage1/bin:$tc/prefix/bin:$PATH"
lean --version
lake --version
# Use a clean copy of the committed source so cached .oleans cannot mask failures.
proof=$(mktemp -d "$engine/.native-build.XXXXXX")
git archive --output="$proof/engine.tar" "$revision"
mkdir "$proof/engine"
tar -xf "$proof/engine.tar" -C "$proof/engine"
(cd "$proof/engine" && lake build)
(cd "$proof/engine" && sh toolchain/check-source-refs.sh)
printf 'job=%s engine=%s lean_source=%s toolchain=%s\n' "$YUREI_BUILD_JOB" "$revision" "$commit" "$key"
