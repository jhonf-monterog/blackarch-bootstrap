# shellcheck shell=bash disable=SC2034,SC2154  # bootstrap.sh has the variables, and uses these
#
# checks.sh - the options, and what has to be true before anything changes (not run on its own).

usage() {
  cat <<END
Usage: $COMMAND [OPTION]

Installs BlackArch with Openbox in Arch Linux, or updates it. Run it as your user, not as root:
it asks for your password once, for sudo, and then nothing else.

  --restore            show which files of yours were replaced
  --restore FILE...    put yours back, and do not replace them again
  --uninstall          remove everything that this installed, and put your files back
  -h, --help           show this help, and change nothing

It needs Arch Linux on a 64-bit Intel or AMD processor, and ${NEEDED_GB} GB free the first time.
What each run writes is kept in $LOG_DIR
END
}

# what it was asked to do, and with what
ACTION=install
FILES=()
read_options() {   # [OPTION]...
  [ $# -gt 0 ] || return 0
  case $1 in
    -h | --help) usage; exit 0 ;;
    --uninstall) ACTION=uninstall ;;
    --restore) ACTION=restore; FILES=("${@:2}") ;;
    *) usage >&2; die "Unknown option: $1" ;;
  esac
}

# the modules do not repeat these checks
preflight() {
  if [ ! -f /etc/arch-release ] || ! command -v pacman >/dev/null; then
    die "This does not look like Arch Linux (/etc/arch-release or pacman is missing)"
  fi
  # BlackArch and many of its tools are not made for the others
  [ "$(uname -m)" = x86_64 ] ||
    die "This computer has a $(uname -m) processor, and a 64-bit Intel or AMD one (x86_64) is needed"
  [ "$(id -u)" -ne 0 ] ||
    die "Run it as your regular user, not as root or with sudo (yay and makepkg refuse to run as root): $COMMAND"
  command -v sudo >/dev/null ||
    die "Sudo is missing: as root, run pacman -S sudo and give your user sudo rights"
  command -v git >/dev/null || die "Git is missing: sudo pacman -S git"
  # the copy in $INSTALL_DIR updates itself with git: a ZIP from GitHub cannot
  [ -e "$SCRIPT_DIR/.git" ] ||
    die "$SCRIPT_DIR is not a git clone, and it has to be one to update itself: git clone $REPO_URL/blackarch-bootstrap.git"
  enough_space
}

# only the first time: later, pacman checks the space of what it downloads
enough_space() {
  local free
  [ ! -d "$INSTALL_DIR" ] || return 0
  free="$(df --output=avail --block-size=1G / | tail -n 1)"
  [ "$free" -ge "$NEEDED_GB" ] || die "There are ${free// /} GB free in /, and $NEEDED_GB GB are needed"
}

# two runs at once would change the same files, so the second one stops. The lock is on
# $MODULES_DIR, which every user can read, and it ends with this script, however it ends
only_one() {
  exec 9< "$MODULES_DIR"
  flock --nonblock 9 || die "Another installation or update is running: wait until it ends"
}

# the logs of the last ten runs, with the one that starts now
remove_old_logs() {
  local logs=("$LOG_DIR"/bootstrap-*.log)
  [ ${#logs[@]} -lt 10 ] || rm -f -- "${logs[@]:0:${#logs[@]}-9}"
}
