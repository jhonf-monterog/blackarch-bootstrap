#!/usr/bin/env bash
#
# Checks how the nine repositories are made, without installing anything: that the scripts, the
# Python and the XML files have no mistakes, that each repository follows the same rules, and
# that the repositories fit together.
#
# This script runs on your computer; what runs inside the container is in container/lint/.
# It checks the same repositories as test.sh, also with SRC=DIRECTORY. GitHub runs it each time
# that one of them changes (.github/workflows/lint.yml), with its name in CHANGED.

set -euo pipefail
cd "$(dirname "$0")"
. common.sh

step "1/3  Create the container"
heading lint.sh
copy_repos
run "Image $IMAGE" image
container="$(docker create "$IMAGE" sleep infinity)"
trap 'docker rm --force "$container" >/dev/null; rm -rf "$REPOS"' EXIT
run "Scripts of the test in the container" docker cp --quiet container "$container:/test"
run "Copies of the repositories in the container" docker cp --quiet "$REPOS" "$container:/test/repos"
run "Start of the container" docker start "$container"

result=0
docker exec --env LIVE --env WIDTH --env CHANGED "$container" bash /test/lint/main.sh || result=1

step "Result"
if [ $result = 0 ]; then
  pass "Everything passed" "$(time_since 0)"
else
  fail "Something failed: see the crosses above" "$(time_since 0)"
  exit 1
fi
