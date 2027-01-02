#!/usr/bin/env bash
#
# Installs a package and opens each one of its tools, as root in a container of its own.

set -euo pipefail
umask 022
. /test/common/output.sh
PACKAGE=$1
SECONDS_OPEN=20   # a tool that is still open after this time works
# a container has no FUSE, with which an AppImage mounts itself: it unpacks itself instead
export DISPLAY=:1 TERM=rxvt-unicode-256color APPIMAGE_EXTRACT_AND_RUN=1

# Docker mounts these files, and an isolated tool cannot have its own /etc on top of a mount
for file in resolv.conf hosts hostname; do
  cp "/etc/$file" "/tmp/$file"
  umount "/etc/$file"
  cp "/tmp/$file" "/etc/$file"
done

heading "$PACKAGE"
mapfile -t tools < <(awk -F '\t' -v package="$PACKAGE" '$3 == package { print $1 }' /opt/apps/.lib/catalog.tsv)

# a mirror that does not answer for a moment is not a failure of the package: once more
installs() {
  local install="/opt/apps/${tools[0]}/run.sh --install"
  runuser --login tester --command "$install" || { sleep 30; runuser --login tester --command "$install"; }
}
run "Installation of $PACKAGE" installs || exit 0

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
    timeout --kill-after 2 $SECONDS_OPEN runuser --login tester \
      --whitelist-environment DISPLAY,TERM,APPIMAGE_EXTRACT_AND_RUN --command \
      'script --quiet --return --command \"stty rows 40 cols 180; exec /opt/apps/$1/run.sh\" /dev/null'
  " < /dev/null 2>&1 | head --bytes 200000 | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/\r//g'
  return "${PIPESTATUS[0]}"
}

# it fails if a program or a library is missing (errors.txt), or if it crashes. A program that
# is not there is in errors.txt, and not here as the codes 126 and 127: some end with them
# after they show their help (packer), or when nobody can give them the password (pkexec)
opens() {   # TOOL
  local code=0 text accepted
  text="$(start "$1")" || code=$?
  accepted="$(awk -F '\t' -v tool="$1" '$1 == tool { print $2 }' /test/tools/exceptions.tsv)"
  if grep --extended-regexp --file /test/tools/errors.txt <<< "$text" |
    grep --extended-regexp --invert-match "${accepted:-^$}"; then return 1; fi
  case $code in
    132 | 134 | 135 | 136 | 139)
      echo "$text"
      echo "It ended with code $code"
      return 1 ;;
  esac
}
for tool in "${tools[@]}"; do run "$tool" opens "$tool" || true; done
