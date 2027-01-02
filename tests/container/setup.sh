#!/usr/bin/env bash
#
# Leaves the container like a freshly installed Arch Linux, with a user who can use sudo and has
# some files that the installation replaces.

set -euo pipefail
. /test/common/output.sh

run "Package databases" pacman -Sy
# vim, because a freshly installed Arch Linux usually has it and the installer changes it to gvim
for package in git sudo vim; do
  run "Package $package" pacman -S --noconfirm --needed $package
done

run "User tester" useradd --create-home tester
can_use_sudo() { echo 'tester ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/tester; }
run "Sudo for tester" can_use_sudo
has_files() {
  echo "# before BlackArch" >> /home/tester/.bashrc
  install -D /dev/stdin /etc/X11/xorg.conf.d/30-touchpad.conf <<< "# before BlackArch"
}
run "Files of tester" has_files

# git takes the repositories to test from /test/repos, and not from GitHub
chmod -R a+rX /test
git config --system protocol.file.allow always
git config --system safe.directory '*'
for repo in $(basename --multiple --suffix .git /test/repos/*.git); do
  run "Copy of $repo instead of the one on GitHub" \
    git config --system "url.file:///test/repos/$repo.insteadOf" "https://github.com/jhonf-monterog/$repo"
done

# what there is before the installation, for checks/uninstall
before() {
  pacman -Qq > /test/packages
  cp /etc/pacman.conf /home/tester/.bashrc /test/
  . /test/common/files.sh && without_package > /test/files
}
run "List of what there is" before
