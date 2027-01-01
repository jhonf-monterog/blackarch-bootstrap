#!/usr/bin/env bash
#
# Writes the packages of some tools, packages or categories of the menu, or all of them.

set -euo pipefail

# the columns of the catalog: directory in /opt/apps, tool, package, repository, command, directory and types
packages_of() {   # [NAME]
  awk -F '\t' -v name="${1:-}" '
    /^#/ { next }
    name == "" || $1 == name || $3 == name || index(" " $7 " ", " " name " ") { print $3 }' /opt/apps/.lib/catalog.tsv
}

if [ $# = 0 ]; then set -- ""; fi
for name in "$@"; do
  found="$(packages_of "$name")"
  if [ -z "$found" ]; then echo "There is no tool, package or category called $name" >&2; exit 1; fi
  echo "$found"
done | sort --unique
