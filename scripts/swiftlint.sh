#!/usr/bin/env bash
# Runs the pinned SwiftLint. On Linux that is the static program of the same release: the
# other one needs libxml2.so.2, which newer distributions no longer ship. The static program cannot
# run custom rules, so a script checks those of `.swiftlint.yml` there.
#
# usage: scripts/swiftlint.sh check|fix <file>...
set -euo pipefail

mode="${1:?usage: scripts/swiftlint.sh check|fix <file>...}"
shift

swiftlint=swiftlint
if [[ "$(uname -s)" == "Linux" ]]; then
  swiftlint=swiftlint-static
fi

case "$mode" in
  check)
    status=0
    "$swiftlint" lint --strict --config .swiftlint.yml "$@" || status=$?
    if [[ "$swiftlint" == swiftlint-static ]]; then
      python3 scripts/check_swiftlint_custom_rules.py "$@" || status=$?
    fi
    exit "$status"
    ;;
  fix)
    exec "$swiftlint" lint --fix --quiet --config .swiftlint.yml "$@"
    ;;
  *)
    echo "usage: scripts/swiftlint.sh check|fix <file>..." >&2
    exit 2
    ;;
esac
