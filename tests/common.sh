#!/usr/bin/env bash
#
# What test.sh, tools.sh and lint.sh use: how the output looks, and copies of the repositories to test.
# The containers use them instead of the ones on GitHub.

. container/common/output.sh
IMAGE=archlinux:latest
REPOS="$(mktemp --directory)"
trap 'rm -rf "$REPOS"' EXIT

image() { docker image inspect "$IMAGE" || docker pull "$IMAGE"; }

copy_repo() {   # NAME DIRECTORY
  local copy="$REPOS/$1.git" branch
  branch="$(git -C "$2" branch --show-current)"
  git init --quiet --bare --initial-branch="${branch:=main}" "$copy"
  git -C "$copy" config receive.shallowUpdate true   # the clone may not have the whole history
  git -C "$2" push --quiet "$copy" "HEAD:refs/heads/$branch"
}

# the last commit of this clone and, with SRC, of the clones of the other repositories that it
# has. The ones of the configurations can be in configs/, as submodules, or next to the others
copy_repos() {
  local repo
  run "Copy of blackarch-bootstrap" copy_repo blackarch-bootstrap ..
  [ -n "${SRC:-}" ] || return 0
  for repo in "$SRC"/blackarch-{packages,openbox}-installer "$SRC"{/blackarch-openbox-installer/configs,}/blackarch-config-*; do
    if [ -e "$repo/.git" ] && [ ! -e "$REPOS/$(basename "$repo").git" ]; then
      run "Copy of $(basename "$repo")" copy_repo "$(basename "$repo")" "$repo"
    fi
  done
}
