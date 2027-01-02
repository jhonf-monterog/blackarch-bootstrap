#!/usr/bin/env bash
#
# The session of the user: openbox, its terminal and the wallpaper.

. /test/common/functions.sh

export DISPLAY=:1

check "Openbox opens a terminal" window urxvt

no_errors() { ! grep --ignore-case "$1" /test/desktop.log; }
check "Openbox starts without errors" no_errors openbox
check "The terminal starts without errors" no_errors urxvt

theme() { xprop -root _OB_THEME | grep blackarch; }
check "Openbox has the BlackArch theme" theme

terminal_configuration() { xrdb -query | grep "perl-ext-common:.*keyboard-select"; }
check "The terminal has the BlackArch configuration" terminal_configuration

wallpaper() { xprop -root _XROOTPMAP_ID | grep pixmap; }
check "The desktop has a wallpaper" wallpaper

# it is painted for one size of the screen: with another one (the window of a virtual machine,
# the one of this browser), the session paints it again
painted_again() {
  local before
  before="$(wallpaper)"
  xrandr --size 1280x720
  for _ in {1..20}; do
    sleep 0.5
    [ "$(wallpaper)" = "$before" ] || return 0
  done
  return 1
}
check "The wallpaper follows the size of the screen" painted_again
xrandr --size 1920x1080
