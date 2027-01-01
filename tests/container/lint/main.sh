#!/usr/bin/env bash
#
# The check of the repositories, as root: it clones them as the installation does.

set -euo pipefail
. /test/common/output.sh
export REPOSITORIES=/repositories
failed=0

heading setup.sh
bash /test/setup.sh

heading lint/main.sh
for package in diffutils shellcheck ruff libxml2 python; do
  run "Package $package" pacman -S --noconfirm --needed "$package"
done
mkdir "$REPOSITORIES"
for name in blackarch-{bootstrap,packages-installer,openbox-installer}; do
  run "Clone of $name" git clone --quiet "https://github.com/jhonf-monterog/$name.git" "$REPOSITORIES/$name"
done
# the last version of each configuration, and not the one that the installer has
for path in $(git config --file "$REPOSITORIES/blackarch-openbox-installer/.gitmodules" --get-regexp '\.path$' | cut -d ' ' -f 2); do
  name="$(basename "$path")"
  run "Clone of $name" git clone --quiet "https://github.com/jhonf-monterog/$name.git" "$REPOSITORIES/$name"
done

step "2/3  Check each repository (lint/repository.sh)"
for directory in "$REPOSITORIES"/*; do
  heading "$(basename "$directory")"
  bash /test/lint/repository.sh "$directory" || failed=1
done

step "3/3  Check that they fit together (lint/project.sh)"
heading lint/project.sh
bash /test/lint/project.sh || failed=1
exit $failed
