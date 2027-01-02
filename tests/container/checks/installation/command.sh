#!/usr/bin/env bash
#
# What blackarch-update does before it changes anything.

. /test/common/functions.sh
REPORT=/home/tester/.local/state/blackarch-bootstrap/report

refuses() {   # TEXT COMMAND...: the command fails, and says the text
  local text=$1 output
  shift
  if output="$("$@" 2>&1)"; then echo "$output"; return 1; fi
  echo "$output"
  [[ $output == *"$text"* ]]
}

shows_its_help() {
  local before
  before="$(stat --format %y "$REPORT")"
  as_tester "blackarch-update --help" | grep '^Usage: blackarch-update' && [ "$(stat --format %y "$REPORT")" = "$before" ]
}
check "The help of blackarch-update changes nothing" shows_its_help
check "An option that does not exist is refused" refuses "Unknown option: --helpp" as_tester "blackarch-update --helpp"
check "Root cannot run it" refuses "not as root" blackarch-update
check "Two updates cannot run at once" refuses "Another installation or update is running" \
  flock --nonblock /opt runuser --login tester --command blackarch-update

check "Without network, it stops before it changes the system" refuses "Cannot reach the mirrors" \
  unshare --net runuser --login tester --command blackarch-update

# the checks of steps/checks.sh, in a computer that is not this one
as_if() {   # COMMANDS
  as_tester "set -u; COMMAND=x SCRIPT_DIR=/opt/blackarch-bootstrap INSTALL_DIR=/nothing NEEDED_GB=5
    . /opt/blackarch-bootstrap/common/functions.sh; . /opt/blackarch-bootstrap/steps/checks.sh; $1"
}
check "A processor that BlackArch does not have is refused" refuses "aarch64 processor" as_if "uname() { echo aarch64; }; preflight"
check "A full disk is refused" refuses "There are 4 GB free" as_if "df() { printf 'Avail\n    4\n'; }; preflight"

# shellcheck disable=SC2016  # the bash of tester reads the variables
keeps_ten_logs() {
  as_if 'LOG_DIR=$(mktemp -d); touch "$LOG_DIR"/bootstrap-{10..25}.log; remove_old_logs; ls "$LOG_DIR"; rm -r "$LOG_DIR"' |
    diff <(printf 'bootstrap-%s.log\n' {17..25}) -
}
check "Only the last logs are kept" keeps_ten_logs
