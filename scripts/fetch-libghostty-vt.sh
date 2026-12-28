#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: scripts/fetch-libghostty-vt.sh <file>

Download one file of the libghostty-vt release named in scripts/ghostty-vt-version.txt,
verify it, and print its path. <file> is one of:

  source          The source release
  deps            The Zig packages the source release builds with
  xcframework     Ghostty's build for Apple platforms
  windows-arm64   Ghostty's builds for Windows (gnu ABI)
  windows-x86_64

Files are kept in <output root>/downloads/<version>/ and verified on every run. A file is
refused unless all of these hold:

  - its minisign signature, and that of the release's SHA256SUMS, match Ghostty's public
    key in scripts/ghostty-vt-minisign.pub
  - each signature's trusted comment names the file it signs
  - its checksum is the one SHA256SUMS lists under its versioned name

The script downloads the minisign it runs, pinned by checksum. On Windows it runs in Git
for Windows' Bash.

Environment:
  GHOSTTY_VT_OUTPUT_DIR     Output root (default: ${XDG_CACHE_HOME:-~/.cache}/tessera/libghostty-vt)
USAGE
}

if [[ $# -ne 1 ]]; then
  usage >&2
  exit 2
fi

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(tr -d '[:space:]' < "$repo_root/scripts/ghostty-vt-version.txt")"
public_key="$repo_root/scripts/ghostty-vt-minisign.pub"

case "$1" in
  source) name="libghostty-vt-$version.tar.gz" ;;
  deps) name="libghostty-vt-$version-deps.tar.gz" ;;
  xcframework) name="ghostty-vt-$version.xcframework.zip" ;;
  windows-arm64) name="ghostty-vt-$version-aarch64-windows-gnu.zip" ;;
  windows-x86_64) name="ghostty-vt-$version-x86_64-windows-gnu.zip" ;;
  -h|--help)
    usage
    exit 0
    ;;
  *)
    echo "error: unknown release file: $1" >&2
    usage >&2
    exit 2
    ;;
esac

# minisign 2.0.1's release archives (https://github.com/jedisct1/minisign/releases).
minisign_version="2.0.1"
case "$(uname -s)" in
  Darwin)
    minisign_archive="minisign-$minisign_version-macos.zip"
    minisign_checksum="ee31659a00637be255009ebfe056a3cd99d7fce08bc4e48dfdabf7e89c95aea6"
    minisign_member="minisign"
    ;;
  Linux)
    minisign_archive="minisign-$minisign_version-linux.tar.gz"
    minisign_checksum="a6e6f0eb5affcd13b730fcd04acc0537c9260ef03eee0b510af2c35255c4273d"
    minisign_member="minisign-linux/$(uname -m)/minisign"
    ;;
  MINGW*|MSYS*)
    minisign_archive="minisign-$minisign_version-win64.zip"
    minisign_checksum="c96dba875b7b8ad9c0e5f1341182ee1854f03f8b0315dfd7faa39a9770297bf9"
    minisign_member="minisign-win64/$(uname -m)/minisign.exe"
    ;;
  *)
    echo "error: unsupported platform: $(uname -s)" >&2
    exit 1
    ;;
esac

output_root="${GHOSTTY_VT_OUTPUT_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/tessera/libghostty-vt}"
downloads="$output_root/downloads/$version"
tools="$output_root/tools/minisign-$minisign_version"
mkdir -p "$downloads" "$tools"

# Downloads $1 to $2 unless it is there; an interrupted download leaves nothing at $2.
download() {
  [[ ! -f "$2" ]] || return 0
  echo "Downloading $1" >&2
  curl -fsSL --retry 3 -o "$2.part.$$" "$1"
  mv "$2.part.$$" "$2"
}

checksum() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum < "$1" | cut -d ' ' -f 1
  else
    shasum -a 256 < "$1" | cut -d ' ' -f 1
  fi
}

refuse() {
  echo "error: refusing $1: $2" >&2
  exit 1
}

archive="$tools/$minisign_archive"
download "https://github.com/jedisct1/minisign/releases/download/$minisign_version/$minisign_archive" "$archive"
[[ "$(checksum "$archive")" == "$minisign_checksum" ]] || refuse "$archive" "its checksum is not the pinned one"
# Unpacked from the checked archive on every run, so a damaged or replaced program never
# decides what is genuine.
unpacked="$(mktemp -d "$tools/run.XXXXXX")"
trap 'rm -rf "$unpacked"' EXIT
case "$archive" in
  *.tar.gz) tar -xzf "$archive" -C "$unpacked" "$minisign_member" ;;
  # Windows' own tar reads zips; Git Bash need not have unzip, and its tar cannot.
  *-win64.zip) "$(cygpath "$SYSTEMROOT")/System32/tar.exe" -xf "$archive" -C "$unpacked" "$minisign_member" ;;
  *) unzip -q "$archive" "$minisign_member" -d "$unpacked" ;;
esac
minisign="$unpacked/$minisign_member"

# Refuses $1 unless Ghostty signed it under its own name.
verify_signature() {
  local path="$downloads/$1" tab=$'\t' return=$'\r' comment
  if ! comment="$("$minisign" -V -Q -p "$public_key" -m "$path" -x "$path.minisig")"; then
    refuse "$path" "its signature does not match $public_key"
  fi
  if [[ "$tab${comment//$return/}$tab" != *"${tab}file:$1$tab"* ]]; then
    refuse "$path" "its signature is for another file ($comment)"
  fi
}

for file in SHA256SUMS "$name"; do
  for part in "$file" "$file.minisig"; do
    download "https://release.files.ghostty.org/libghostty-vt/$version/$part" "$downloads/$part"
  done
  verify_signature "$file"
done
listed="$(awk -v name="$name" '$2 == name || $2 == "*" name { print $1 }' "$downloads/SHA256SUMS")"
[[ -n "$listed" ]] || refuse "$downloads/$name" "SHA256SUMS does not list it"
[[ "$(checksum "$downloads/$name")" == "$listed" ]] || refuse "$downloads/$name" "its checksum is not the one in SHA256SUMS"

printf '%s\n' "$downloads/$name"
