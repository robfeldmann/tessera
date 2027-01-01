#!/usr/bin/env bash
# Checks or fixes the order of the declarations between `// swiftformat:sort:begin` and
# `:end` in the given files, with the one SwiftFormat rule `.swiftformat` enables.
#
# Each file goes through standard input. Given a path, SwiftFormat also reads
# `.swift-version`, and with that file and `--rules` its 0.64.8 Linux release crashes. The
# crash is the one of https://github.com/swiftformat/SwiftFormat/issues/2173.
set -euo pipefail

usage="usage: scripts/sort-declarations.sh check|fix <file>..."
mode="${1:?$usage}"
shift
if [[ "$mode" != check && "$mode" != fix ]]; then
  echo "$usage" >&2
  exit 2
fi
if ! command -v swiftformat > /dev/null; then
  echo "Missing SwiftFormat. Run 'mise install' first." >&2
  exit 1
fi

sorted="$(mktemp)"
trap 'rm -f "$sorted"' EXIT
status=0
for file in "$@"; do
  if [[ ! -r "$file" ]]; then
    echo "$file: cannot be read" >&2
    status=1
  fi
done
while IFS= read -r file; do
  if ! swiftformat stdin --config .swiftformat --cache ignore --quiet < "$file" > "$sorted"; then
    echo "$file: SwiftFormat failed" >&2
    status=1
  elif ! cmp -s "$file" "$sorted"; then
    if [[ "$mode" == fix ]]; then
      cat "$sorted" > "$file"
    else
      echo "$file: declarations between the sort markers are out of order" >&2
      diff -u "$file" "$sorted" >&2 || true
      status=1
    fi
  fi
done < <(grep -ls 'swiftformat:sort' -- "$@" /dev/null)
exit "$status"
