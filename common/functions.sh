# shellcheck shell=bash
#
# functions.sh - what bootstrap.sh and the install.sh of each module use (not run on its own):
# the messages, the report, the errors and how a file is copied to the system.

if [ -t 1 ]; then
  C_B=$'\e[1m'; C_R=$'\e[1;31m'; C_G=$'\e[1;32m'; C_Y=$'\e[1;33m'; C_C=$'\e[1;36m'; C_0=$'\e[0m'
else
  C_B=""; C_R=""; C_G=""; C_Y=""; C_C=""; C_0=""
fi

# ---------------------------------------------------------------------------
# messages. result, warn, fail and die also add a line to the report ($REPORT is its file):
# one for each thing that is done, to know exactly which one fails

FAILED=0
report() { [ -z "${REPORT:-}" ] || printf '  - %s\n' "$*" >> "$REPORT"; }
msg()    { printf '%s==>%s %s%s%s\n' "$C_G" "$C_0" "$C_B" "$*" "$C_0"; }
info()   { printf '%s  ->%s %s\n' "$C_C" "$C_0" "$*"; }
result() { info "$*"; report "$*"; }
warn()   { printf '%s==> WARNING:%s %s\n' "$C_Y" "$C_0" "$*" >&2; report "WARNING: $*"; }
# a step that failed without stopping the rest: the exit code is not 0 at the end
# shellcheck disable=SC2034  # the scripts that use this file read it
fail()   { printf '%s==> WARNING:%s %s\n' "$C_Y" "$C_0" "$*" >&2; report "FAILED: $*"; FAILED=1; }
die()    { printf '%s==> ERROR:%s %s\n' "$C_R" "$C_0" "$*" >&2; report "FAILED: $*"; echo die > "$ERR_MARK"; exit 1; }

# ---------------------------------------------------------------------------
# errors. The ERR trap is inherited by subshells: the ERR_MARK file makes only the
# first failure (the most precise one) show up, not one line per level

ERR_MARK="$(mktemp)"
trap 'rm -f "$ERR_MARK"' EXIT
on_error() {   # FILE LINE
  local code=$?
  if [ ! -s "$ERR_MARK" ]; then
    echo "$2" > "$ERR_MARK"
    printf '%s==> ERROR:%s Line %s of %s: %s (exit code %s)\n' "$C_R" "$C_0" "$2" "${1##*/}" "$BASH_COMMAND" "$code" >&2
    report "FAILED: Line $2 of ${1##*/}: $BASH_COMMAND"
    [ -z "${LOG_FILE:-}" ] || printf 'Full log in %s\n' "$LOG_FILE" >&2
  fi
  exit 1
}
trap 'on_error "${BASH_SOURCE[0]}" "$LINENO"' ERR

# exec loses the EXIT trap: its temporary file goes first
reexec() { rm -f "$ERR_MARK"; exec "$@"; }

# ---------------------------------------------------------------------------
# files

# runs a command as the owner of PATH: the user in their home, and root outside
as_owner() {   # PATH COMMAND...
  case $1 in
    "$HOME"/*) "${@:2}" ;;
    *) sudo "${@:2}" ;;
  esac
}

# copies SRC to DST, which is replaced if it exists. Without MODE: 755 if SRC can be run, or 644
put() {   # SRC DST [MODE]
  local mode=${3:-644}
  if [ $# -eq 2 ] && [ -x "$1" ]; then mode=755; fi
  as_owner "$2" install -D -m "$mode" "$1" "$2" || die "File $2: it could not be copied"
  result "File $2"
}
