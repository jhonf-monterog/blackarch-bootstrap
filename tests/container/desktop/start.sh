#!/usr/bin/env bash
#
# The desktop of the user tester in the browser, as root. It is the main process of the
# container, so it also starts when the container is stopped and started again.

set -euo pipefail
exec &> /test/desktop.log

# 1. Wait until main.sh has installed everything. No program runs for a moment, not even
# sleep, when the upgrade of the system replaces glibc
until [ -e /test/installed ]; do sleep 1 || true; done

# 2. Xvnc, a display that takes the size of the browser window. It has no password,
# but only this container can connect to it
export DISPLAY=:1
rm -f /tmp/.X1-lock /tmp/.X11-unix/X1   # what is left when the container is stopped
Xvnc $DISPLAY -geometry 1920x1080 -rfbport 5900 -localhost -SecurityTypes None -AlwaysShared -nolisten tcp &
until xrandr >/dev/null 2>&1; do sleep 1; done

# 3. The session, as the login screen starts it, with a terminal
runuser --login tester --whitelist-environment DISPLAY --command '
  blackarch-max-resolution() { :; }   # here the browser decides the size
  . /etc/xprofile
  xrdb -nocpp -merge ~/.Xresources
  (sleep 3; exec urxvt -geometry 100x28+40+40) &
  exec dbus-run-session openbox-session' &

# 4. The wallpaper, again each time the size changes
while sleep 1; do
  size="$(xrandr | head -n 1)"
  if [ "$size" != "${painted:-}" ] && sh /home/tester/.fehbg 2>/dev/null; then painted=$size; fi
done &

# 5. noVNC, the web page that shows it. 127.0.0.1 and not localhost, which can be ::1, where
# Xvnc does not listen
cp /test/desktop/index.html /usr/share/webapps/novnc/index.html
exec websockify --web /usr/share/webapps/novnc 6080 127.0.0.1:5900
