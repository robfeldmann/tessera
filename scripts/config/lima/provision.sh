#!/usr/bin/env bash
# Provisions a Linux guest; scripts/vm.py runs it as the guest user on every start, with the
# Swift version as its argument. Each step is skipped once done.
set -euo pipefail

swift_version="$1"
zig_version="0.17.0"
arch="$(uname -m)"

packages=(
  binutils-gold
  build-essential
  ca-certificates
  curl
  git
  gnupg2
  libcurl4-openssl-dev
  libedit2
  libncurses-dev
  libpython3-dev
  libsqlite3-0
  libxml2-dev
  libz3-dev
  pkg-config
  tzdata
  unzip
  xz-utils
  zip
  zlib1g-dev
)
if ! dpkg -s "${packages[@]}" >/dev/null 2>&1; then
  # The first boot's own apt runs can still hold the lock.
  sudo apt-get -o DPkg::Lock::Timeout=600 update
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y "${packages[@]}"
fi

cd "$HOME"
if [[ ! -x "$HOME/.local/share/swiftly/bin/swiftly" ]]; then
  curl -fsSLO "https://download.swift.org/swiftly/linux/swiftly-${arch}.tar.gz"
  tar -xzf "swiftly-${arch}.tar.gz"
  ./swiftly init --skip-install --quiet-shell-followup --assume-yes
fi
# shellcheck disable=SC1091
source "$HOME/.local/share/swiftly/env.sh"
# The first toolchain installed becomes swiftly's default. No `--use`: from inside a
# checkout it rewrites that checkout's `.swift-version`.
swiftly list | grep -q "^Swift $swift_version " || swiftly install "$swift_version" --assume-yes

case "$arch" in
  aarch64 | arm64) zig_arch="aarch64" ;;
  x86_64 | amd64) zig_arch="x86_64" ;;
  *)
    echo "unsupported Zig architecture: $arch" >&2
    exit 1
    ;;
esac
mkdir -p "$HOME/.local/zig" "$HOME/.local/bin"
cd "$HOME/.local/zig"
if [[ ! -x "zig-${zig_arch}-linux-${zig_version}/zig" ]]; then
  curl -fsSLO "https://ziglang.org/download/${zig_version}/zig-${zig_arch}-linux-${zig_version}.tar.xz"
  tar -xf "zig-${zig_arch}-linux-${zig_version}.tar.xz"
fi
ln -sfn "$HOME/.local/zig/zig-${zig_arch}-linux-${zig_version}/zig" "$HOME/.local/bin/zig"
