# shellcheck shell=bash
#
# What all the checks use. Each script fails if any of its checks fails.

. /test/common/output.sh
failed=0
trap '[ $? = 0 ] && exit $failed' EXIT

check() { run "$@" || failed=1; }   # NAME COMMAND...

as_tester() { runuser --login tester --command "$1"; }

# waits for an open window of that program
window() {
  local id
  for _ in {1..20}; do
    for id in $(xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do
      xprop -id "$id" WM_CLASS | grep --ignore-case "$1" && return
    done
    sleep 1
  done
  return 1
}
