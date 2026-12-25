#!/usr/bin/env bash
# Runs the selected toolchain's `docc`: Xcode's through xcrun on macOS, and the swift.org
# toolchain's from PATH elsewhere.
set -euo pipefail
if [[ "$(uname -s)" == "Darwin" ]]; then
  exec xcrun docc "$@"
fi
exec docc "$@"
