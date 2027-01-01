#!/usr/bin/env bash
#
# Installs a package and opens each one of its tools, as root in a container of its own.

set -euo pipefail
umask 022
. /test/common/output.sh
PACKAGE=$1
SECONDS_OPEN=20   # a tool that is still open after this time works
export DISPLAY=:1 TERM=rxvt-unicode-256color

# Docker mounts these files, and an isolated tool cannot have its own /etc on top of a mount
for file in resolv.conf hosts hostname; do
  cp "/etc/$file" "/tmp/$file"
  umount "/etc/$file"
  cp "/tmp/$file" "/etc/$file"
done

heading "$PACKAGE"
mapfile -t tools < <(awk -F '\t' -v package="$PACKAGE" '$3 == package { print $1 }' /opt/apps/.lib/catalog.tsv)

run "Installation of $PACKAGE" runuser --login tester --command "/opt/apps/${tools[0]}/run.sh --install" || exit 0

# all the packages are 20 GB: this one is deleted if no other one needs it
if pacman --sync --info --info "$PACKAGE" | grep '^Required By *: None' > /dev/null; then
  rm -f "/var/cache/pacman/pkg/$PACKAGE"-[0-9]*
fi

Xvfb $DISPLAY -screen 0 1920x1080x24 -nolisten tcp &> /dev/null &
until [ -e /tmp/.X11-unix/X1 ]; do sleep 0.1; done

# without network and with processes of its own, which end with it. "script" gives it a terminal
# without anyone typing: the ones that ask for something end
start() {   # TOOL
  unshare --net --pid --fork --kill-child --mount-proc bash -c "
    ip link set lo up
    timeout --kill-after 2 $SECONDS_OPEN runuser --login tester --whitelist-environment DISPLAY,TERM --command \
      'script --quiet --return --command \"stty rows 40 cols 180; exec /opt/apps/$1/run.sh\" /dev/null'
  " < /dev/null 2>&1 | head --bytes 200000 | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/\r//g'
  return "${PIPESTATUS[0]}"
}

# it fails if a program or a library is missing (errors.txt), or if it crashes
opens() {   # TOOL
  local code=0 text
  text="$(start "$1")" || code=$?
  if grep --extended-regexp --file /test/tools/errors.txt <<< "$text"; then return 1; fi
  case $code in
    126 | 127 | 132 | 134 | 135 | 136 | 139)
      echo "$text"
      echo "It ended with code $code"
      return 1 ;;
  esac
}
for tool in "${tools[@]}"; do run "$tool" opens "$tool" || true; done
