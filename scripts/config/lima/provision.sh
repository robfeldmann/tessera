#!/usr/bin/env bash
# Provisions a Linux guest; scripts/vm.py runs it as the guest user on every start, with the
# Swift version and the Ubuntu release as its arguments. Each step is skipped once done.
set -euo pipefail

swift_version="$1"
ubuntu_version="$2"
# TESSERA_LINUX_VM_NAME can name a guest that was created for another release.
# shellcheck disable=SC1091
source /etc/os-release
if [[ "$VERSION_ID" != "$ubuntu_version" ]]; then
  echo "this guest runs Ubuntu $VERSION_ID, not $ubuntu_version; use another VM name or delete it" >&2
  exit 1
fi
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
# Unpacked but unconfigured packages do not count: an interrupted install leaves them so.
installed="$(dpkg-query -W -f '${Status}\n' "${packages[@]}" 2>/dev/null | grep -c '^install ok installed$' || true)"
if [[ "$installed" != "${#packages[@]}" ]]; then
  # The first boot's own apt runs can still hold the lock, and `dpkg` does not wait for it
  # as `apt-get` does below. Exit 1 is a package whose dependency is missing, which
  # `--fix-broken` repairs; a held lock exits 2.
  deadline=$((SECONDS + 600))
  until sudo DEBIAN_FRONTEND=noninteractive dpkg --configure -a || [[ $? == 1 ]]; do
    ((SECONDS < deadline)) || exit 1
    sleep 10
  done
  sudo apt-get -o DPkg::Lock::Timeout=600 update
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y --fix-broken "${packages[@]}"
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
  # Moved into place whole, so an interrupted `tar` leaves no `zig` a later start accepts.
  rm -rf extracting "zig-${zig_arch}-linux-${zig_version}"
  mkdir extracting
  tar -xf "zig-${zig_arch}-linux-${zig_version}.tar.xz" -C extracting
  mv "extracting/zig-${zig_arch}-linux-${zig_version}" .
  rmdir extracting
fi
ln -sfn "$HOME/.local/zig/zig-${zig_arch}-linux-${zig_version}/zig" "$HOME/.local/bin/zig"
