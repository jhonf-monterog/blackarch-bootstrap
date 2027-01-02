#!/usr/bin/env bash
#
# The look of the GTK programs.

. /test/common/functions.sh

setting() { as_tester "dconf read /org/gnome/desktop/interface/$1" | grep --fixed-strings "$2"; }   # KEY VALUE
check "The GTK 4 programs have the mouse pointer of the others" setting cursor-theme "'Adwaita-small'"
check "The GTK 4 programs have the font of the others" setting font-name "Terminus"
check "The mouse pointer is installed" test -s /usr/share/icons/Adwaita-small/cursors/default
