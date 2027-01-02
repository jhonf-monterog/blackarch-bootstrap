#!/usr/bin/env bash
#
# The program that puts each screen at its highest resolution, with screens that are not there:
# an xrandr that shows the ones of a file and writes down what it is asked to do.

. /test/common/functions.sh
FAKE="$(mktemp --directory)"

cat > "$FAKE/xrandr" <<'END'
#!/bin/sh
[ ! -e "$FAKE/closed" ] || exit 1
case $1 in --query | --current) cat "$FAKE/screens" ;; *) echo "$*" >> "$FAKE/asked" ;; esac
END
# xev says twice that the screens changed: before the second time, a monitor was plugged in. Then
# the display is closed
cat > "$FAKE/xev" <<'END'
#!/bin/sh
echo "RRScreenChangeNotify event, serial 18"
sleep 0.5
cat "$FAKE/plugged" >> "$FAKE/screens"
echo "RRNotify event, serial 18"
sleep 0.5
touch "$FAKE/closed"
END
# shellcheck disable=SC2016  # the program reads the variable
printf '#!/bin/sh\nexit "$NO_MACHINE"\n' > "$FAKE/systemd-detect-virt"
chmod +x "$FAKE"/*
export FAKE NO_MACHINE=1 DISPLAY=:9

LAPTOP='eDP-1 connected primary 1280x720+0+0 (normal left inverted right) 344mm x 194mm
   1920x1080i    60.00
   1920x1080     60.02 +  59.97
   1280x720      60.00*'
MONITOR='HDMI-1 connected (normal left inverted right) 527mm x 296mm
   1920x1080     60.00 +
   2560x1440     59.95   144.00'
UNPLUGGED='DP-1 disconnected 1920x1080+1920+0 (normal left inverted right) 0mm x 0mm'

asks() {   # SCREENS WHAT_IT_ASKS [OPTION]
  echo "$1" > "$FAKE/screens"
  : > "$FAKE/asked"
  PATH="$FAKE:$PATH" timeout 5 blackarch-max-resolution "${@:3}"
  diff <(printf '%s' "$2") "$FAKE/asked"
}
ONE='--output eDP-1 --mode 1920x1080 --rate 60.02 --pos 0x0'
TWO="$ONE --output HDMI-1 --mode 2560x1440 --rate 144.00 --right-of eDP-1"
check "A screen goes to its highest resolution, and not interlaced" asks "$LAPTOP" "$ONE"$'\n'
THERE="${LAPTOP/60.00\*/60.00}"
check "A screen that is already there does not change" asks "${THERE/60.02 +/60.02*+}" ""
check "Two screens go one next to the other" asks "$LAPTOP"$'\n'"$MONITOR" "$TWO"$'\n'
check "A screen that was unplugged is turned off" asks "$LAPTOP"$'\n'"$UNPLUGGED" "$ONE --output DP-1 --off"$'\n'
NO_MACHINE=0 check "A virtual machine has the resolution of its window" \
  asks "${MONITOR/HDMI-1/Virtual-1}" '--output Virtual-1 --mode 1920x1080 --rate 60.00 --pos 0x0'$'\n'

check "Its help changes nothing" asks "$LAPTOP" "" --help
refused() { ! blackarch-max-resolution --wath; }
check "An option that does not exist is refused" refused
echo "$MONITOR" > "$FAKE/plugged"
check "A screen that is plugged in is used" asks "$LAPTOP" "$ONE"$'\n'"$TWO"$'\n' --watch
rm -r "$FAKE"
