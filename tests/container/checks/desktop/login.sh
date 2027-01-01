#!/usr/bin/env bash
#
# The login screen. It opens in another display, because it paints the whole screen.

. /test/common/functions.sh

login_screen() {
  timeout 25 xinit /usr/lib/lxdm/lxdm-greeter-gtk -- /usr/bin/Xvnc :2 -localhost -SecurityTypes None &
  for _ in {1..20}; do
    sleep 1
    DISPLAY=:2 xprop -name lxdm-greeter-gtk WM_CLASS && break
  done && pkill lxdm-greeter
}
check "The login screen opens" login_screen
