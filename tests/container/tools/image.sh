#!/usr/bin/env bash
#
# Leaves the container with everything that blackarch-packages-installer installs except the
# packages of the AUR: no tool needs them, and what they bring would hide what a tool lacks.

set -euo pipefail
umask 022
export TERM=xterm
. /test/common/output.sh

heading setup.sh
bash /test/setup.sh

heading blackarch-packages-installer
INSTALLER=/opt/blackarch-packages-installer
COMMON=/opt/blackarch-bootstrap/common/functions.sh   # bootstrap.sh gives it to the modules
for repo in blackarch-bootstrap blackarch-packages-installer; do
  run "Clone of $repo" git clone --quiet "https://github.com/jhonf-monterog/$repo.git" "/opt/$repo"
done
# shellcheck disable=SC2016
run "List of packages without the ones of the AUR" sed --in-place '/^\[aur\]/,$d' "$INSTALLER/packages.conf"
run "Installation" runuser --login tester --command "COMMON=$COMMON $INSTALLER/install.sh"
run "Package xorg-server-xvfb" pacman -S --noconfirm --needed xorg-server-xvfb
# the desktop creates them, and some tools do not open without them
run "Directories of the user" runuser --login tester --command 'mkdir --parents ~/.config ~/.local/share'
