#!/bin/bash
# Copyright 2026 The ampersnake contributors
# SPDX-License-Identifier: Apache-2.0

# Checks that this folder's files are those that SHA256SUMS pins, that src/table.rt is what table/ makes from the HTML
# Standard's entities.json, and that ampersnake reads every name of it, and html5lib-tests' character references, right.
#
#   conformance/run.sh           fails if one of these does not hold
#   conformance/run.sh --table   writes src/table.rt anew

set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
[ $# = 0 ] || [ "$*" = --table ] || { echo "usage: $0 [--table]" >&2; exit 2; }
sha256sum --check --strict --quiet SHA256SUMS
made=$(mktemp)
trap 'rm -f "$made"' EXIT
../tools/bazel.sh build //table
bazel-bin/table/table > "$made"
if [ "$*" = --table ]; then
  cat "$made" > ../src/table.rt
  exit
fi
cmp "$made" ../src/table.rt || { echo "error: src/table.rt is not what table/ makes from whatwg/entities.json" >&2; exit 1; }
../tools/bazel.sh build //:conformance
bazel-bin/conformance
