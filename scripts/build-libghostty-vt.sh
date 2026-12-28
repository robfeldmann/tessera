#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: scripts/build-libghostty-vt.sh [--force] [--variant <name>] [--update-headers]

Install one variant of the libghostty-vt release named in scripts/ghostty-vt-version.txt
under:

  ${GHOSTTY_VT_OUTPUT_DIR:-${XDG_CACHE_HOME:-~/.cache}/tessera/libghostty-vt}/<version>/<variant>/

scripts/fetch-libghostty-vt.sh downloads and verifies what a variant is made from:

  macos-universal                       Ghostty's XCFramework; nothing is compiled
  linux-arm64, linux-x86_64             The source release, for glibc 2.28
  linux-musl-arm64, linux-musl-x86_64   The source release, for musl
  windows-arm64, windows-x86_64         Ghostty's Windows zips; nothing is compiled

Zig cross-compiles, so any host builds the Linux variants. macos-universal needs a Mac.
Any host installs the Windows variants; on Windows, run this in Git for Windows' Bash.

The Ghostty headers are committed under Sources/CGhosttyVT/include/ghostty/. The script
fails when they differ from the release's headers and names the files; for a new version,
pass --update-headers to copy the release's headers over them.

Options:
  --force           Install again even when the variant is already installed
  --variant NAME    Variant to install (default: the host's)
  --update-headers  Copy the release's headers over the committed ones

Prerequisites:
  - curl
  - Linux variants: the Zig version the release asks for (`mise install` provides it)
  - macos-universal: Xcode's command-line tools

Environment:
  GHOSTTY_VT_OUTPUT_DIR     Output root (default: ${XDG_CACHE_HOME:-~/.cache}/tessera/libghostty-vt)
USAGE
}

force=0
update_headers=0
variant=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --force)
      force=1
      shift
      ;;
    --variant)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "error: --variant needs a name" >&2
        exit 2
      fi
      variant="$2"
      shift 2
      ;;
    --update-headers)
      update_headers=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(tr -d '[:space:]' < "$repo_root/scripts/ghostty-vt-version.txt")"
fetch="$repo_root/scripts/fetch-libghostty-vt.sh"

if [[ -z "$variant" ]]; then
  case "$(uname -s)-$(uname -m)" in
    Darwin-*) variant="macos-universal" ;;
    Linux-aarch64|Linux-arm64) variant="linux-arm64" ;;
    Linux-x86_64) variant="linux-x86_64" ;;
    # Git for Windows' uname -m names its own architecture, which arm64 Windows emulates.
    MINGW*-ARM64-*) variant="windows-arm64" ;;
    MINGW*-x86_64) variant="windows-x86_64" ;;
    *)
      echo "error: unsupported host $(uname -s) $(uname -m); pass --variant" >&2
      exit 2
      ;;
  esac
fi

zig_target=""
library_name="libghostty-vt.a"
case "$variant" in
  macos-universal) recipe="xcframework" ;;
  windows-arm64|windows-x86_64)
    recipe="windows-zip"
    library_name="ghostty-vt-static.lib"
    ;;
  linux-arm64) zig_target="aarch64-linux-gnu.2.28" ;;
  linux-x86_64) zig_target="x86_64-linux-gnu.2.28" ;;
  linux-musl-arm64) zig_target="aarch64-linux-musl" ;;
  linux-musl-x86_64) zig_target="x86_64-linux-musl" ;;
  *)
    echo "error: unknown variant: $variant" >&2
    exit 2
    ;;
esac
# A baseline CPU keeps the library portable; Zig otherwise may use the build machine's.
zig_flags=("-Dtarget=$zig_target" -Dcpu=baseline -Doptimize=ReleaseFast)
[[ -z "$zig_target" ]] || recipe="zig build ${zig_flags[*]}"

output_root="${GHOSTTY_VT_OUTPUT_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/tessera/libghostty-vt}"
# Absolute, because Zig runs in the source's directory, and without symlinks, because its
# build runs tools by paths relative to the packages, which break under one.
mkdir -p "$output_root"
output_root="$(cd "$output_root" && pwd -P)"
export GHOSTTY_VT_OUTPUT_DIR="$output_root"
install_dir="$output_root/$version/$variant"
metadata="$install_dir/build-metadata.txt"

check_committed_headers() {
  local released="$install_dir/include/ghostty"
  local committed="$repo_root/Sources/CGhosttyVT/include/ghostty"
  if [[ "$update_headers" == "1" ]]; then
    rm -rf "$committed"
    cp -R "$released" "$committed"
    echo "Updated the committed Ghostty headers: $committed"
    return
  fi
  local differences
  # Git on Windows may check the committed headers out with CRLF.
  if ! differences="$(diff -rq --strip-trailing-cr "$released" "$committed" 2>&1)"; then
    echo "error: the committed Ghostty headers differ from those of libghostty-vt $version:" >&2
    printf '%s\n' "$differences" >&2
    echo "Copy the release's with: scripts/build-libghostty-vt.sh --update-headers" >&2
    exit 1
  fi
}

# The macOS library must hold both architectures and run on every macOS Tessera supports.
check_macos_library() {
  local library="$1" supported arch deployment_target
  supported="$(sed -n 's/^ *\.macOS(\.v\([0-9_]*\)).*/\1/p' "$repo_root/Package.swift" | tr _ .)"
  if [[ -z "$supported" ]]; then
    echo "error: found no macOS platform in Package.swift" >&2
    exit 1
  fi
  for arch in arm64 x86_64; do
    if ! lipo "$library" -verify_arch "$arch"; then
      echo "error: $library has no $arch slice" >&2
      exit 1
    fi
    deployment_target="$(otool -arch "$arch" -l "$library" | awk '$1 == "minos" { print $2 }' | sort -uV | tail -n 1)"
    if [[ -z "$deployment_target" || "$(printf '%s\n' "$deployment_target" "$supported" | sort -V | tail -n 1)" != "$supported" ]]; then
      echo "error: $library ($arch) needs macOS ${deployment_target:-<unknown>}; Tessera supports $supported" >&2
      exit 1
    fi
    echo "$arch: deployment target macOS $deployment_target"
  done
}

library="$install_dir/lib/$library_name"
header="$install_dir/include/ghostty/vt.h"
if [[ "$force" == "0" && -f "$library" && -f "$header" &&
  "$(sed -n 's/^recipe=//p' "$metadata" 2>/dev/null)" == "$recipe" ]]; then
  check_committed_headers
  echo "libghostty-vt already installed: $install_dir"
  exit 0
fi

work="$output_root/build/$version/$variant"
rm -rf "$work" "$install_dir"
mkdir -p "$work/source" "$install_dir/lib" "$install_dir/include"
trap 'rm -rf "$work"' EXIT

if [[ "$variant" == windows-* ]]; then
  windows_archive="$("$fetch" "$variant")"
  if [[ "$(uname -s)" == MINGW* || "$(uname -s)" == MSYS* ]]; then
    # Windows' own tar reads zips; Git Bash need not have unzip, and its tar cannot.
    "$(cygpath "$SYSTEMROOT")/System32/tar.exe" -xf "$windows_archive" -C "$work"
  else
    unzip -q "$windows_archive" -d "$work"
  fi
  release="$work/$(basename "$windows_archive" .zip)"
  cp "$release/lib/$library_name" "$install_dir/lib/"
  cp -R "$release/include/ghostty" "$install_dir/include/"
  license="$release/LICENSE"
else
  source_archive="$("$fetch" source)"
  tar -xzf "$source_archive" -C "$work/source" --strip-components 1
  license="$work/source/LICENSE"
fi

if [[ "$variant" == "macos-universal" ]]; then
  xcframework_archive="$("$fetch" xcframework)"
  unzip -q "$xcframework_archive" 'ghostty-vt.xcframework/macos-arm64_x86_64/*' -d "$work"
  slice="$work/ghostty-vt.xcframework/macos-arm64_x86_64"
  check_macos_library "$slice/libghostty-vt.a"
  cp "$slice/libghostty-vt.a" "$install_dir/lib/"
  cp -R "$slice/Headers/ghostty" "$install_dir/include/"
elif [[ -n "$zig_target" ]]; then
  if ! command -v zig >/dev/null 2>&1; then
    echo "error: zig is not on PATH (run \`mise install\`)" >&2
    exit 1
  fi
  deps_archive="$("$fetch" deps)"
  mkdir "$work/deps"
  tar -xzf "$deps_archive" -C "$work/deps" --strip-components 1
  # With --system, Zig takes every package from that directory and fetches nothing. Ghostty
  # asks for an empty global cache beside it. Its build refuses a Zig it does not support.
  (
    cd "$work/source"
    ZIG_GLOBAL_CACHE_DIR="$work/zig-cache" zig build \
      --system "$work/deps" --prefix "$install_dir" "${zig_flags[@]}"
  )
fi
cp "$license" "$install_dir/LICENSE"
for file in "$library" "$header"; do
  if [[ ! -f "$file" ]]; then
    echo "error: the install is missing $file" >&2
    exit 1
  fi
done

# Written last: it marks the install as complete.
cat > "$metadata" <<METADATA
version=$version
variant=$variant
recipe=$recipe
METADATA

check_committed_headers
echo "Installed libghostty-vt: $install_dir"
