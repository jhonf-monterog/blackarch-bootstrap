#!/usr/bin/env bash
#
# What is left after uninstalling: only what there was before (setup.sh wrote it down).

. /test/common/functions.sh
. /test/common/files.sh

# diff is not here any more: it came with base-devel
equal() { ! comm -3 --nocheck-order "$1" "$2" | grep .; }   # FILE FILE
check "The packages are the ones of before" equal /test/packages <(pacman -Qq)
check "The configuration of pacman is the one of before" equal /test/pacman.conf /etc/pacman.conf
check "The .bashrc of the user is the one of before" equal /test/.bashrc /home/tester/.bashrc
check "The file that was given back is still there" grep "# before BlackArch" /etc/X11/xorg.conf.d/30-touchpad.conf
check "What was changed by hand is kept" grep --recursive "! changed by hand" /var/lib/blackarch-bootstrap/copies

no_more_files() { ! comm -13 /test/files <(without_package) | grep --invert-match "^/var/lib/blackarch-bootstrap/copies"; }
check "No file is left" no_more_files
check "The login screen is not enabled" test ! -e /etc/systemd/system/display-manager.service
