#!/usr/bin/env bash
#
# The login screen. It opens in another display, because it paints the whole screen.

. /test/common/functions.sh

GREETER="$(sed --quiet 's/^greeter=//p' /etc/lxdm/lxdm.conf)"
login_screen() {
  timeout 25 xinit "$GREETER" -- /usr/bin/Xvnc :2 -localhost -SecurityTypes None &
  for _ in {1..20}; do
    sleep 1
    DISPLAY=:2 xprop -name lxdm-greeter-gtk WM_CLASS && break
  done && DISPLAY=:2 setxkbmap -query > /test/keyboard && pkill lxdm-greeter
}
check "The login screen opens" login_screen
check "The login screen has the Spanish keyboard" grep "layout: *es" /test/keyboard
