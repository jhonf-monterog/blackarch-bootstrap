#!/usr/bin/env bash
#
# The test, as root: the user tester installs everything as the README says, updates it and
# uses the desktop.

set -euo pipefail
umask 022   # docker exec can leave new files writable by everyone
export TERM=xterm   # docker exec does not set it and the bash of tester needs it
. /test/common/output.sh

# runs all the checks of a directory, even if one fails, to show everything that is wrong
run_checks() {
  local failed=0 script
  for script in "/test/checks/$1"/*.sh; do
    heading "$(basename "$script")"
    bash "$script" || failed=1
  done
  return $failed
}

# what blackarch-bootstrap wrote about the thing that failed: from the end of the previous one
what_failed() {   # TEXT LOG
  TEXT="$1" awk '
    index($0, ENVIRON["TEXT"]) { exit }
    /^  -> |^==> WARNING: / { n = 0; next }
    { lines[n++] = $0 }
    END { for (i = (n > 20 ? n - 20 : 0); i < n; i++) print lines[i] }' "$2"
}

# runs blackarch-bootstrap as tester. It writes a line in its report for each thing it does,
# which is shown as soon as it is done
REPORT=/home/tester/.local/state/blackarch-bootstrap/report
run_bootstrap() {   # COMMAND
  local log command running=1 result=0 failed=0 i=0 start=$SECONDS line text
  log="$(mktemp)"
  runuser --login tester --command "mkdir --parents ${REPORT%/*} && : > $REPORT"
  runuser --login tester --command "$1" >"$log" 2>&1 </dev/null &
  command=$!
  exec 3<"$REPORT"
  while [ $running = 1 ]; do
    kill -0 $command 2>/dev/null || running=0   # the report is read once more after it ends
    while read -r line <&3; do
      if [ "$LIVE" = 1 ]; then clear_line; fi
      text="${line#- }"
      case $text in
        "$line") heading "${line%% *}"; continue ;;   # a module
        "WARNING: "*) warn "${text#*: }" "$(time_since "$start")" ;;
        "FAILED: "*)
          failed=1
          fail "${text#*: }" "$(time_since "$start")"
          sleep 1   # the log can arrive later than the report
          what_failed "${text#*: }" "$log" | details ;;
        "STOPPED: "*) ;;   # because of the last failure
        *) pass "$text" "$(time_since "$start")" ;;
      esac
      start=$SECONDS
    done
    if [ "$LIVE" = 1 ] && [ $running = 1 ]; then moving_line $((i++)) "$(time_since "$start")" "$log"; fi
    sleep 0.2 || true   # it cannot run while the upgrade of the system replaces glibc
  done
  exec 3<&-
  if [ "$LIVE" = 1 ]; then clear_line; fi
  wait $command || result=$?
  if [ $result != 0 ] && [ $failed = 0 ]; then
    fail "It stopped with code $result"
    tail -n 20 "$log" | details
  fi
  rm "$log"
  return $result
}

# waits up to a minute
wait_for() {   # COMMAND...
  for _ in {1..60}; do
    if "$@"; then return; fi
    sleep 1
  done
  cat /test/desktop.log
  return 1
}

step "1/7  Make it a freshly installed Arch Linux"
heading setup.sh
bash /test/setup.sh

step "2/7  Install everything"
heading git
run "Clone of blackarch-bootstrap" runuser --login tester --command \
  "git clone --quiet https://github.com/jhonf-monterog/blackarch-bootstrap.git /tmp/blackarch-bootstrap"
run_bootstrap "cd /tmp/blackarch-bootstrap && ./bootstrap.sh"
rm -rf /tmp/blackarch-bootstrap   # what is installed does not need it

step "3/7  Check what was installed (checks/installation)"
run_checks installation

step "4/7  Update everything"
run_bootstrap blackarch-update

step "5/7  Check it again, after updating (checks/installation)"
run_checks installation

# from now on, the repositories are the ones on GitHub
rm -rf /test/repos /etc/gitconfig

step "6/7  Open the desktop"
heading desktop/start.sh
run "Package tigervnc" pacman -S --noconfirm --needed tigervnc
run "Package novnc" pacman -S --noconfirm --needed novnc
touch /test/installed   # desktop/start.sh waits for it
export DISPLAY=:1
run "Display" wait_for xrandr
openbox_runs() { xprop -root _NET_SUPPORTING_WM_CHECK | grep window; }
run "Session of openbox" wait_for openbox_runs
run "Page http://localhost:6080" wait_for curl --silent --show-error --fail --output /dev/null http://localhost:6080

step "7/7  Check the open desktop (checks/desktop)"
run_checks desktop
