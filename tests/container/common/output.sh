# shellcheck shell=bash
#
# What the test shows in the terminal: each step between two separators, the script that runs,
# and a line with a check or a cross for each thing it does, as soon as it is done.

# LIVE is 1 in a terminal: colours, and a line that moves. test.sh gives both variables to the
# container, which writes in the same terminal without knowing it
if [ -z "${LIVE:-}" ]; then
  LIVE=0 WIDTH=80
  if [ -t 1 ]; then LIVE=1 WIDTH="$(tput cols)"; fi
  if [ "$WIDTH" -gt 100 ]; then WIDTH=100; fi
  export LIVE WIDTH
fi

BOLD="" RED="" GREEN="" YELLOW="" BLUE="" GREY="" RESET=""
if [ "$LIVE" = 1 ]; then
  BOLD=$'\e[1m' RED=$'\e[1;31m' GREEN=$'\e[1;32m' YELLOW=$'\e[1;33m' BLUE=$'\e[1;34m' GREY=$'\e[90m' RESET=$'\e[0m'
fi

separator() {
  local line
  printf -v line "%${WIDTH}s" ""
  echo "$GREY${line// /─}$RESET"
}

step() {   # TITLE
  echo
  separator
  echo "  $BOLD$1$RESET"
  separator
}

heading() { echo "  $BLUE$1$RESET"; }   # SCRIPT

time_since() {   # SECOND
  local seconds=$((SECONDS - $1))
  if [ $seconds -ge 60 ]; then echo "$((seconds / 60)) min $((seconds % 60)) s"; else echo "$seconds s"; fi
}

pass() { item "$GREEN✔$RESET" "$@"; }   # TEXT [TIME]
fail() { item "$RED✖$RESET" "$@"; }
warn() { item "$YELLOW!$RESET" "$@"; }
item() {   # SYMBOL TEXT [TIME]
  local time=${3:-} lines
  case $time in "0 s" | "1 s") time="" ;; esac   # only of what takes a while
  mapfile -t lines < <(fold --spaces --width $((WIDTH - 7 - ${#time})) <<< "$2")
  if [ -n "$time" ]; then printf -v lines[0] "%-$((WIDTH - 7 - ${#time}))s %s" "${lines[0]}" "$GREY$time$RESET"; fi
  echo "    $1 ${lines[0]}"
  if [ ${#lines[@]} -gt 1 ]; then printf '      %s\n' "${lines[@]:1}"; fi
}

# the line that moves: what a command is doing, which is the last line it wrote
SYMBOLS=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
moving_line() {   # NUMBER TEXT LOG
  local text
  text="$2  $(tail -n 1 "$3" | tr -cd '[:print:]')"
  printf '\r\e[K    %s %s' "$BLUE${SYMBOLS[$1 % 10]}$RESET" "${text:0:WIDTH - 6}"
}
clear_line() { printf '\r\e[K'; }

# it moves until it is stopped, or until this script ends
progress() {   # NAME LOG
  local start=$SECONDS i=0
  while kill -0 $$ 2>/dev/null; do
    moving_line $((i++)) "$1  $(time_since "$start")" "$2"
    sleep 0.2
  done
}

# what a command wrote, under the thing that failed
details() { fold --spaces --width $((WIDTH - 8)) | sed "s/^/      $GREY│$RESET /"; }

# runs a command or a function; if it fails, it shows the end of what it wrote: its last 20
# lines, or DETAILS=NUMBER
run() {   # NAME COMMAND...
  local name=$1 start=$SECONDS result=0 log command progress
  shift
  log="$(mktemp)"
  "$@" >"$log" 2>&1 </dev/null &
  command=$!
  if [ "$LIVE" = 1 ]; then progress "$name" "$log" 2>/dev/null & progress=$!; fi
  wait $command || result=$?
  if [ "$LIVE" = 1 ]; then
    kill $progress
    wait $progress 2>/dev/null || true
    clear_line
  fi
  if [ $result = 0 ]; then
    pass "$name" "$(time_since "$start")"
  else
    fail "$name" "$(time_since "$start")"
    tail -n "${DETAILS:-20}" "$log" | details
  fi
  rm "$log"
  return $result
}
