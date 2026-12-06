#!/bin/sh
# Run from the checked-out engine in a native build container.
set -eu
: "${K3SM_ROOTFS:?requires a native pod}"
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
# once per key and reused. The key covers the Lean commit, the patch hash, the build
# recipe, the compiler and SDK identity, every pinned source in sources.lock and the platform.
# It is built in place in a content-addressed directory: libuv and Lean record absolute install
# paths, so the directory cannot be renamed after the build.
#
# A build of an untrusted ref must never write to the shared cache. The build queue names
# the kind of build in YUREI_BUILD_PROFILE: "trusted" or "isolated". Only an explicit
# "trusted" uses the shared cache. "isolated" and an unset variable both build the
# toolchain into a throwaway directory removed on exit, so a missing or misspelled marker
# costs a rebuild, never a write to the shared cache. Any other value stops the run.
# This guards honest runs only: the script comes from the ref under test, so the isolated
# build environment must also keep the shared cache out of reach.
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
# Same compiler path, new Xcode: hash the compiler versions and the SDK's availability macros.
identity=$("$CC" --version && "$CXX" --version && printf '#include <Availability.h>\n' | "$CC" -E -dM -x c -)
key=$(printf 'lean=%s %s\npatch=%s\nrecipe=%s\ncc=%s cxx=%s\ncompiler=%s\nplatform=Darwin-arm64\n%s\n' \
    "$commit" "$ref" "$patch_hash" "$recipe_hash" "$CC" "$CXX" "$identity" "$(cat toolchain/sources.lock)" |
    shasum -a 256 | cut -c1-32)
tc="$cache/$key"
lock="$cache/$key.lock"
mkdir -p "$cache"

# One line per installed file (hash) and symlink (target, plus the hash of a file target).
manifest() (
    cd "$tc" || exit 1
    {
        find prefix lean-build/stage1 -type f -print0 | xargs -0 shasum -a 256
        find prefix lean-build/stage1 -type l | while IFS= read -r link; do
            if test -f "$link"; then digest=$(shasum -a 256 < "$link"); else digest=-; fi
            printf 'link %s -> %s %s\n' "$link" "$(readlink "$link")" "$digest"
        done
    } | LC_ALL=C sort
)

# Hash verification: complete marker, matching key, and an installed tree identical to the
# manifest (no changed, missing or extra files or links).
verify_toolchain() {
    test -f "$tc/COMPLETE" && test "$(cat "$tc/KEY" 2>/dev/null)" = "$key" &&
        test -x "$tc/lean-build/stage1/bin/lake" && test -x "$tc/lean-build/stage1/bin/lean" &&
        manifest 2>/dev/null | cmp -s - "$tc/MANIFEST"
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
    manifest > "$tc/MANIFEST"
    : > "$tc/COMPLETE"
}

building=0
proof=
cleanup() {
    # A build this run started but did not finish leaves nothing reusable behind.
    if test "$building" = 1; then rm -rf "${tc:?}"; fi
    test -z "$proof" || rm -rf "${proof:?}"
    test -z "$throwaway" || rm -rf "${throwaway:?}"
}
trap cleanup EXIT
trap 'exit 1' INT TERM

# Kernel file lock on descriptor 9, taken through perl so this shell keeps holding it.
# Mode 1 is shared (use the toolchain), mode 2 is exclusive (build it). The system drops the
# lock when the run and its children exit or die, so there is never a stale lock to remove.
lock_toolchain() {
    perl -e 'alarm 10800; open(my $fh, ">&=", 9) or die "lock descriptor: $!\n"; flock($fh, $ARGV[0]) or die "lock: $!\n"' "$1" ||
        { echo "could not lock toolchain $key" >&2; exit 1; }
}
exec 9>>"$lock"

start=$(date +%s)
lock_toolchain 1
if verify_toolchain; then echo "toolchain cache hit: $key"
else
    # Exactly one run per key builds. The others wait here, then find it built.
    lock_toolchain 2
    if verify_toolchain; then echo "toolchain cache hit: $key"
    else
        if test -e "$tc"; then echo "cached toolchain failed verification: rebuilding $key"
        else echo "toolchain cache miss: building $key"; fi
        building=1
        # Subshell: the build's TMPDIR (deleted when it ends), PATH and pkg-config settings
        # must not reach the proof run, which then sees the same environment on hit and miss.
        (build_toolchain)
        building=0
    fi
    lock_toolchain 1
fi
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
# Using the toolchain must leave it unchanged, or the next run could not reuse it.
verify_toolchain || {
    echo "toolchain failed verification after the proof run: $key" >&2
    manifest | diff "$tc/MANIFEST" - | head -n 20 >&2
    exit 1
}
echo "toolchain verified after use; total $(( $(date +%s) - start ))s"
printf 'engine=%s lean_source=%s toolchain=%s\n' "$revision" "$commit" "$key"
