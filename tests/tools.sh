#!/usr/bin/env bash
#
# Opens the BlackArch tools and shows the ones that do not open.
#
#   ./tools.sh                all of them: it takes hours and downloads about 30 GB
#   ./tools.sh NAME...        only these tools, packages or categories of the menu
#   ./tools.sh --continue     the ones that were left when the last test of all of them stopped
#   PART=3/20 ./tools.sh      the third of 20 parts of them: GitHub opens the 20 at once every
#                             Monday (.github/workflows/tools.yml)
#   DETAILS=200 ./tools.sh    with the last 200 lines of what each failure wrote, and not 20
#
# A tool opens as the menu opens it: with its help, when the catalog has the option that shows
# it, and without arguments when it does not. It passes if no program or library is missing
# and it does not crash.
#
# Each package is installed in a container of its own, as clean as a new installation: in a
# shared one, what a package installs would hide what another one lacks. The tools open there
# without network, as they open from the menu.
#
# This script runs on your computer; what runs inside the containers is in container/tools/.
# It opens as many packages at once as your computer has processors, or JOBS=NUMBER, and it
# tests the same repositories as test.sh, also with SRC=DIRECTORY.

set -euo pipefail
cd "$(dirname "$0")"
. common.sh
LABEL=blackarch-bootstrap-tools   # to remove only the containers of this test
TOOLS=blackarch-tools             # the image that the containers use
CACHE=blackarch-tools-cache       # a volume: what several packages need is downloaded once
RESULTS=results                   # a file for each package, with what is shown of it
PRIVILEGES=(--cap-add SYS_ADMIN --cap-add NET_ADMIN
  --security-opt seccomp=unconfined --security-opt apparmor=unconfined)

remove_containers() {
  docker ps --all --quiet --filter "label=$LABEL" | xargs --no-run-if-empty docker rm --force --volumes
}
trap 'echo; remove_containers >/dev/null; exit 130' INT TERM

# 1. The image: an Arch Linux with everything installed except the tools

step "1/3  Create the image of the containers"
heading tools.sh
copy_repos
run "Image $IMAGE" image
run "Removal of the containers of the last test" remove_containers
container="$(docker create --label "$LABEL" --hostname blackarch --privileged \
  --volume "$CACHE:/var/cache/pacman/pkg" "$IMAGE" sleep infinity)"
run "Scripts of the test in the container" docker cp --quiet container "$container:/test"
run "Copies of the repositories in the container" docker cp --quiet "$REPOS" "$container:/test/repos"
run "Start of the container" docker start "$container"
docker exec --env LIVE --env WIDTH "$container" bash /test/tools/image.sh
run "Image $TOOLS" docker commit "$container" "$TOOLS"
run "Removal of the container" remove_containers

# 2. A container for each package

step "2/3  Open the tools"
continue=0
if [ "${1:-}" = --continue ]; then continue=1; shift; fi
packages="$(docker run --rm --label "$LABEL" "$TOOLS" bash /test/tools/packages.sh "$@")"
# PART=N/TOTAL: one package of each TOTAL, from the Nth one. All the parts together have them all
if [[ ${PART:-} =~ ^([0-9]+)/([1-9][0-9]*)$ ]]; then
  packages="$(awk -v part="${BASH_REMATCH[1]}" -v total="${BASH_REMATCH[2]}" 'NR % total == part % total' <<< "$packages")"
elif [ -n "${PART:-}" ]; then
  fail "PART is NUMBER/TOTAL, like 3/20, and not $PART"
  exit 1
fi
mkdir -p "$RESULTS"
if [ $continue = 1 ]; then
  packages="$(comm -23 <(sort <<< "$packages") <(find "$RESULTS" -type f -printf '%f\n' | sort))"
else
  find "$RESULTS" -type f -delete
fi

open_package() {   # PACKAGE
  local text
  text="$(docker run --rm --label "$LABEL" --hostname blackarch "${PRIVILEGES[@]}" \
    --memory 4g --pids-limit 3000 --shm-size 256m \
    --volume /var/lib/apps --volume "$CACHE:/var/cache/pacman/pkg" --env LIVE --env WIDTH --env DETAILS \
    "$TOOLS" bash /test/tools/package.sh "$1" 2>&1)" ||
    text+=$'\n'"$(fail "The container of $1 stopped")"
  echo "$text" | tee "$RESULTS/$1"
}
jobs=0
for package in $packages; do
  if [ $((jobs++)) -ge "${JOBS:-$(nproc)}" ]; then wait -n; fi
  open_package "$package" &
done
wait

# 3. The ones that do not open

step "3/3  Result"
opened="$(cat "$RESULTS"/* | grep ✔ | grep --count --invert-match "Installation of" || true)"
failed="$(cat "$RESULTS"/* | grep --count ✖ || true)"   # also the packages that are not installed
echo "    $opened tools open"
if [ "$failed" = 0 ]; then
  pass "Everything passed" "$(time_since 0)"
else
  cat "$RESULTS"/* | grep ✖
  echo
  fail "$failed do not open: the reason of each one is above and in tests/$RESULTS" "$(time_since 0)"
  exit 1
fi
