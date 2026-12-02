#!/usr/bin/env bash
#
# mayhem/build.sh — Qv2ray: build upstream's own CMake (QV2RAY_UI_TYPE=CLI, the static
# qv2ray_baselib holding the share-link parsers) twice:
#   1) build-mayhem-fuzz/: the whole library with $SANITIZER_FLAGS $DEBUG_FLAGS + the libFuzzer
#      harnesses in mayhem/harnesses/ (and their -standalone reproducers), hooked in through
#      mayhem/fuzz_targets.cmake (CMAKE_PROJECT_qv2ray_INCLUDE) — no upstream file is edited;
#   2) build-mayhem-test/: upstream's Catch2 test suite (BUILD_TESTING=ON) with normal flags,
#      run by mayhem/test.sh.
# Both build dirs match upstream's `build**/` .gitignore entry. Submodules (QJsonStruct,
# plugin-interface, uvw, libuv, ...) come from the checkout (mayhem.yml checks out recursively);
# system Qt5/gRPC/protobuf/curl come from apt (Dockerfile). Re-runnable and offline.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
: "${SRC:=/mayhem}"
export CC CXX
cd "$SRC"

for sm in 3rdparty/QJsonStruct/QJsonStruct.cmake src/plugin-interface/QvPluginInterface.cmake 3rdparty/uvw/src/uvw.hpp 3rdparty/libuv/CMakeLists.txt; do
  [ -f "$sm" ] || { echo "missing submodule content: $sm (check out with --recursive)" >&2; exit 1; }
done

COMMON_ARGS=(-G Ninja -DQV2RAY_UI_TYPE=CLI -DQV2RAY_AUTO_DEPLOY=OFF -DQV2RAY_HAS_BUILTIN_PLUGINS=OFF
             -DQV2RAY_HAS_SINGLEAPPLICATION=OFF)

# 1) Sanitized library + fuzz harnesses. The library is compiled with SanitizerCoverage
#    (-fsanitize=fuzzer-no-link) so libFuzzer sees edges in Qv2ray's parsers, not only in the harness.
COV_FLAGS="-fsanitize=fuzzer-no-link"
# libFuzzer harnesses (+ a -standalone run-once reproducer each) and file-input targets (their own
# reproducer; see mayhem/harnesses/fuzz_vmess_new.cpp for why it is one input per process).
FUZZ_TARGETS=(fuzz_vmess fuzz_vless fuzz_ss fuzz_ssd fuzz_config_to_string)
FILE_INPUT_TARGETS=(fuzz_vmess_new)
cmake -S . -B build-mayhem-fuzz "${COMMON_ARGS[@]}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_FLAGS_RELEASE="-O1" -DCMAKE_CXX_FLAGS_RELEASE="-O1" \
  -DCMAKE_C_FLAGS="$SANITIZER_FLAGS $COV_FLAGS $DEBUG_FLAGS" \
  -DCMAKE_CXX_FLAGS="$SANITIZER_FLAGS $COV_FLAGS $DEBUG_FLAGS" \
  -DBUILD_TESTING=OFF \
  -DCMAKE_PROJECT_qv2ray_INCLUDE="$SRC/mayhem/fuzz_targets.cmake" \
  -DMAYHEM_FUZZ=ON \
  -DMAYHEM_LIB_FUZZING_ENGINE="$LIB_FUZZING_ENGINE" \
  -DMAYHEM_STANDALONE_MAIN="$STANDALONE_FUZZ_MAIN" \
  -DMAYHEM_LSAN_OFF="$SRC/mayhem/lsan_off.cc"  # LSan off at build time, linked into every fuzz + standalone binary
targets=("${FILE_INPUT_TARGETS[@]}")
for t in "${FUZZ_TARGETS[@]}"; do targets+=("$t" "$t-standalone"); done
cmake --build build-mayhem-fuzz -j"$MAYHEM_JOBS" --target "${targets[@]}"
for t in "${FUZZ_TARGETS[@]}"; do
  install -m 0755 "build-mayhem-fuzz/$t" "$SRC/$t"
  install -m 0755 "build-mayhem-fuzz/$t-standalone" "$SRC/$t-standalone"
done
for t in "${FILE_INPUT_TARGETS[@]}"; do install -m 0755 "build-mayhem-fuzz/$t" "$SRC/$t"; done

# 2) Upstream test suite, normal flags (realping needs the network and is not built).
cmake -S . -B build-mayhem-test "${COMMON_ARGS[@]}" \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON \
  -DCMAKE_C_FLAGS="$COVERAGE_FLAGS" -DCMAKE_CXX_FLAGS="$COVERAGE_FLAGS"
cmake --build build-mayhem-test -j"$MAYHEM_JOBS" --target parse_ss_url parse_vmess_url parse_vless_url generation qjsonio
