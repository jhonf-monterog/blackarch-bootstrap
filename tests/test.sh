#!/usr/bin/env bash
#
# Installs everything in a clean Arch Linux container, updates it, uninstalls it, installs it
# again and checks the result of each thing. The container, blackarch, stays running, with its
# desktop at http://localhost:6080; the next test replaces it.
#
# This script runs on your computer; what runs inside the container is in container/:
#   main.sh   the test, step by step
#   setup.sh  leaves the container like a freshly installed Arch Linux
#   checks/   the checks, one script for each topic: installation/, after installing and
#             after updating; uninstall/, after uninstalling, and desktop/, at the end, with
#             the desktop open
#   common/   what all the checks use, and how the output looks
#   desktop/  the desktop in the browser
#
# It tests the last commit of this clone. The other repositories come from GitHub or,
# to test their changes before publishing them, from a directory with their clones:
#   SRC=DIRECTORY ./test.sh

set -euo pipefail
cd "$(dirname "$0")"
. common.sh
NAME=blackarch
LABEL=blackarch-bootstrap-test   # to replace only the container of the last test

# 1. Copies of the repositories to test

step "Create the container"
heading test.sh
copy_repos

# 2. The container. The isolated tools need a volume, because they do not work on the file
# system of Docker. The desktop has no password, so only this computer can open it

run "Image $IMAGE" image

old="$(docker ps --all --quiet --filter "label=$LABEL")"
if [ -n "$old" ]; then run "Removal of the container of the last test" docker rm --force --volumes "$old"; fi

run "Container $NAME" \
  docker create --name "$NAME" --label "$LABEL" --hostname blackarch --privileged --stop-signal KILL \
  --shm-size 256m --volume /var/lib/apps --publish 127.0.0.1:6080:6080 \
  "$IMAGE" bash -c 'bash /test/desktop/start.sh; sleep infinity'
run "Scripts of the test in the container" docker cp --quiet container "$NAME:/test"
run "Copies of the repositories in the container" docker cp --quiet "$REPOS" "$NAME:/test/repos"
run "Start of the container" docker start "$NAME"
trap 'echo; docker rm --force --volumes "$NAME" >/dev/null; exit 130' INT

# 3. The test

result=0
docker exec --env LIVE --env WIDTH "$NAME" bash /test/main.sh || result=1

step "Result"
if [ $result = 0 ]; then
  echo "    The desktop of the container is at http://localhost:6080"
  pass "Everything passed" "$(time_since 0)"
else
  fail "Something failed: see the crosses above" "$(time_since 0)"
  echo "    To look inside the container: docker exec --interactive --tty $NAME su - tester"
  exit 1
fi
