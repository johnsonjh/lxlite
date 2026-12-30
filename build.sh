#!/bin/sh

set -eu

project_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)

compiler=${FPC:-fpc}

build_one() {
  fpc_arch=$1
  fpc_os=$2

  set --

  if [ -n "${fpc_arch}" ]; then
    set -- "$@" "-P${fpc_arch}"
  fi

  if [ -n "${fpc_os}" ]; then
    set -- "$@" "-T${fpc_os}"
  fi

  target_os=$("${compiler}" "$@" -iTO)
  target_cpu=$("${compiler}" "$@" -iTP)

  case "${target_os}" in
  '' | *[!a-zA-Z0-9_-]*)
    echo "Invalid FPC target OS: ${target_os}" >&2; exit 1
    ;;
  *)
    ;;
  esac

  case "${target_cpu}" in
  '' | *[!a-zA-Z0-9_-]*)
    echo "Invalid FPC target CPU: ${target_cpu}" >&2; exit 1
    ;;
  *)
    ;;
  esac

  build_dir="${project_dir}/build/${target_os}-${target_cpu}"
  mkdir -p "${build_dir}"

  set -- "$@" -B -Mdelphi -O3 -Fucommon "-FU${build_dir}" "-FE${build_dir}"

  if [ -n "${FPC_UNIT_ROOT:-}" ]; then
    set -- "$@" -n \
      "-Fu${FPC_UNIT_ROOT}/rtl" \
      "-Fu${FPC_UNIT_ROOT}/rtl-console" \
      "-Fu${FPC_UNIT_ROOT}/rtl-objpas" \
      "-Fu${FPC_UNIT_ROOT}/rtl-extra" \
      "-Fu${FPC_UNIT_ROOT}/fv"
  fi

  if [ -n "${FPC_TOOL_DIR:-}" ]; then
    set -- "$@" "-FD${FPC_TOOL_DIR}"
    resource_compiler="${FPC_TOOL_DIR}/fpcres"
  else
    resource_compiler=${FPCRES:-fpcres}
  fi

  python3 "${project_dir}/src/convert_os2_rc.py" \
    "${project_dir}/src/lxlite.rc" "${build_dir}/lxlite-fpc.rc"

  python3 "${project_dir}/src/convert_os2_rc.py" \
    "${project_dir}/src/os2api.rc" "${build_dir}/os2api-fpc.rc"

  "${resource_compiler}" -of res "${build_dir}/lxlite-fpc.rc" \
    -o "${project_dir}/src/lxlite.res"

  "${resource_compiler}" -of res "${build_dir}/os2api-fpc.rc" \
    -o "${project_dir}/src/os2api.res"

  (cd "${project_dir}/src" && "${compiler}" "$@" lxLite.pas)

  cp "${project_dir}/contrib/lxLite.cfg" "${build_dir}/lxLite.cfg"

  printf 'lxLite (%s-%s): %s\n' "${target_os}" "${target_cpu}" "${build_dir}/lxLite"
}

if [ "${FPCARCH:-}" = universal ]; then
  if [ "${FPCOS:-}" != darwin ]; then
    echo "FPCARCH=universal requires FPCOS=darwin" >&2
    exit 2
  fi
  if ! command -v lipo >/dev/null 2>&1; then
    echo "lipo is required for a universal macOS build (install Xcode Command Line Tools)" >&2
    exit 1
  fi
  build_one aarch64 darwin
  build_one x86_64 darwin
  universal_dir="${project_dir}/build/darwin-universal"
  mkdir -p "${universal_dir}"
  lipo -create \
    "${project_dir}/build/darwin-aarch64/lxLite" \
    "${project_dir}/build/darwin-x86_64/lxLite" \
    -output "${universal_dir}/lxLite"
  cp "${project_dir}/contrib/lxLite.cfg" "${universal_dir}/lxLite.cfg"
  printf 'lxLite (darwin-universal): %s\n' "${universal_dir}/lxLite"
else
  build_one "${FPCARCH:-}" "${FPCOS:-}"
fi
