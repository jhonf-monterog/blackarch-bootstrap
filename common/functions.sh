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

# reads PATH as the user, or as root when the user cannot
as_reader() {   # PATH COMMAND...
  if [ -r "$1" ]; then "${@:2}"; else sudo "${@:2}"; fi
}
exists() { as_reader "$1" test -e "$1" || as_reader "$1" test -L "$1"; }   # PATH
same() { as_reader "$2" diff --recursive --brief --no-dereference "$1" "$2" >/dev/null 2>&1; }   # SRC PATH

# what the user had is not lost when a file is replaced. $KEPT has:
#   installed/PATH    each file as it was installed the last time
#   copies/RUN/PATH   what each run replaced or deleted that was of the user. copies.tsv has the list,
#                     and whether it was there "before" the installation or was "changed" later
#   yours             the paths that the user took back (--restore), which are not replaced again
KEPT=/var/lib/blackarch-bootstrap
export RUN="${RUN:-$(date +%Y%m%d-%H%M%S)}"

# PATH is of the user when it is not what goes there now (SRC), nor what was installed the last
# time. When that is not known, nor any other version of SRC
is_yours() {   # SRC PATH
  if ! exists "$2" || same "$1" "$2"; then return 1; fi
  if [ -e "$KEPT/installed$2" ]; then
    ! same "$KEPT/installed$2" "$2"
  else
    ! sudo git -C "$(dirname "$1")" cat-file -e "$(as_reader "$2" git hash-object -- "$2" 2>/dev/null)" 2>/dev/null
  fi
}

keep_copy() {   # PATH
  local copy="$KEPT/copies/$RUN$1" when=before
  if [ -e "$KEPT/installed$1" ]; then when=changed; fi
  # only root reads them: they can come from a private directory
  { sudo install -d "$KEPT" && sudo install -d -m 700 "$KEPT/copies" && sudo install -d "$(dirname "$copy")" &&
    sudo cp -a -- "$1" "$copy" && printf '%s\t%s\t%s\n' "$RUN" "$1" $when | sudo tee -a "$KEPT/copies.tsv" >/dev/null; } ||
    die "Copy of your $1: it could not be made, so the file was not replaced"
  result "Copy of your $1"
}

# what the user took back stays there until the user deletes it
taken_back() {   # PATH
  grep -qxF -- "$1" "$KEPT/yours" 2>/dev/null || return 1
  if exists "$1"; then return 0; fi
  { grep -vxF -- "$1" "$KEPT/yours" || true; } | sudo tee "$KEPT/yours.new" >/dev/null
  sudo mv "$KEPT/yours.new" "$KEPT/yours"
  return 1
}

# the part that put and put_directory share: it fails when PATH has to stay as it is
make_room() {   # SRC PATH
  if taken_back "$2"; then result "$2 is yours: it stays"; return 1; fi
  if is_yours "$1" "$2"; then keep_copy "$2"; fi
}
remember() {   # SRC PATH
  if same "$1" "$KEPT/installed$2"; then return 0; fi
  sudo install -d "$(dirname "$KEPT/installed$2")"
  sudo rm -rf "$KEPT/installed$2"
  sudo cp -dR "$1" "$KEPT/installed$2"
}

# copies SRC to DST, which is replaced if it exists. Without MODE: 755 if SRC can be run, or 644
put() {   # SRC DST [MODE]
  local mode=${3:-644}
  if [ $# -eq 2 ] && [ -x "$1" ]; then mode=755; fi
  make_room "$1" "$2" || return 0
  as_owner "$2" install -D -m "$mode" "$1" "$2" || die "File $2: it could not be copied"
  remember "$1" "$2"
  result "File $2"
}

# the same with a directory that is a single thing, like a theme: it is replaced whole, so
# nothing of an older version stays
put_directory() {   # SRC DST
  make_room "$1" "$2" || return 0
  { as_owner "$2" mkdir -p "$(dirname "$2")" && as_owner "$2" rm -rf "$2" && as_owner "$2" cp -dR "$1" "$2"; } ||
    die "Directory $2: it could not be copied"
  remember "$1" "$2"
  result "Directory $2"
}

# deletes what is in the way, with a copy
take_away() {   # PATH
  if ! exists "$1"; then return 0; fi
  if taken_back "$1"; then result "$1 is yours: it stays"; return 0; fi
  keep_copy "$1"
  as_owner "$1" rm -rf "$1" || die "$1: it could not be deleted"
  result "Removal of $1"
}
