#!/usr/bin/env bash
#
# Clones in this directory the repositories that have a branch with that name and are not here yet.
# GitHub tests with them (SRC): a change that needs several repositories has the same branch in each
# one, and is tested whole before it gets to main. The other repositories are the ones of main.
#
# Usage: branches.sh BRANCH

set -euo pipefail

for name in blackarch-{{packages,openbox}-installer,config-{openbox,x11,gtk,lxdm,bash,vim}}; do
  url="https://github.com/jhonf-monterog/$name.git"
  if [ ! -e "$name" ] && git ls-remote --exit-code "$url" "refs/heads/$1"; then
    git clone --quiet --branch "$1" "$url"
  fi
done
