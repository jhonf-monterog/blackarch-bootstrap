#!/usr/bin/env bash
#
# The files of the user that were replaced: setup.sh wrote some before the installation.

. /test/common/functions.sh
COPIES=/var/lib/blackarch-bootstrap/copies
TOUCHPAD=/etc/X11/xorg.conf.d/30-touchpad.conf

copy_of() { grep --fixed-strings "$2" "$COPIES"/*"$1"; }   # PATH TEXT
check "The .bashrc that the user had is kept" copy_of /home/tester/.bashrc "# before BlackArch"
check "Only root reads the copies" test "$(stat --format %a "$COPIES")" = 700
check "The command shows what was replaced" as_tester "blackarch-update --restore | grep --line-regexp /home/tester/.bashrc"

gives_back() { as_tester "blackarch-update --restore $TOUCHPAD" && grep "# before BlackArch" "$TOUCHPAD"; }
change_by_hand() { echo "! changed by hand" >> /home/tester/.Xresources; }
if [ ! -f "${COPIES%/*}/yours" ]; then
  check "The command gives back a file" gives_back
  check "A file is changed by hand, before updating" change_by_hand
else   # after updating
  check "An update does not replace what was given back" grep "# before BlackArch" "$TOUCHPAD"
  check "An update keeps what was changed by hand" copy_of /home/tester/.Xresources "! changed by hand"
  check "An update replaces it" eval "! grep '! changed by hand' /home/tester/.Xresources"
fi
