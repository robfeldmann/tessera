#!/usr/bin/env bash
# Opens a demo for the demo browser, `mise run dev:demos`, in a Rex pane to the right of it.
#
# Usage: demo-launch.sh NAME [HANDLE]
#
# HANDLE is what an earlier run printed: the block of the demo it opened, which is closed
# first. No other block is ever closed. The new block's id is printed. TESSERA_BINARY names
# the built `tessera`. A failure prints its reason as the first line of standard error.
set -euo pipefail

name=$1
previous=${2:-}

if [[ -z "${REX_BLOCK:-}" ]]; then
  echo "Not in Rex. Run: mise run dev:launch $name" >&2
  exit 1
fi
if [[ -z "${TESSERA_BINARY:-}" ]]; then
  echo "TESSERA_BINARY is not set. Run: mise run dev:demos" >&2
  exit 1
fi
root=$(cd "$(dirname "$0")/.." && pwd)

if [[ -n "$previous" ]]; then
  # The demo may have quit, which closed its pane already.
  rex block close "$previous" >/dev/null 2>&1 || true
fi

created=$(rex split -b "$REX_BLOCK" --split=right --json --cwd "$root" --label "$name" -- \
  "$TESSERA_BINARY" launch "$name")
# The demo is open by now, so an id that cannot be read is no failure: it only stays open.
jq -r '.block_ids[0] // empty' <<<"$created" || true
