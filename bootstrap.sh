#!/usr/bin/env bash
#
# bootstrap.sh - from a freshly installed Arch Linux to the finished system in one run.
#
# It only clones the modules, runs them in order and keeps them up to date:
#   1. blackarch-packages-installer   the software: system upgrade, BlackArch
#                                     repository, yay, /opt/apps and packages.conf
#   2. blackarch-openbox-installer    the Openbox layer: desktop, menu, login, themes
#
# A module is a repository with an install.sh that:
#   - runs as your user, calls sudo itself and asks nothing
#   - loads the file $COMMON (common/functions.sh), with what this script and the modules share
#   - adds a line to the file $REPORT for each thing it does or that fails, for the summary
#     (the functions of $COMMON do it)
#   - exits with 0 if everything went well, 2 if it finished but something failed
#     (the next module runs), or another code if it had to stop (the rest does not run)
#   - can be run again to apply its current version: that is how the system is updated
#
# This repository and the modules are kept in /opt, so the clone this was run from
# can be deleted. They belong to root: blackarch-update runs them and they use sudo.
#
# Installing and updating are the same: the repositories are downloaded first (if that
# fails, the system does not change) and then the modules run in order. The copy in
# /opt, which blackarch-update runs (system > update in the Openbox menu), also
# updates itself first.
#
# Usage: ./bootstrap.sh     as your user, not as root; it takes no options

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_URL="https://github.com/jhonf-monterog"
# the copies blackarch-update uses, whatever folder this was cloned into
MODULES_DIR=/opt
INSTALL_DIR="$MODULES_DIR/blackarch-bootstrap"
# in the order they run
MODULES=(blackarch-packages-installer blackarch-openbox-installer)

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/blackarch-bootstrap"
LOG_DIR="${STATE_DIR}/logs"
LOG_FILE="${LOG_DIR}/bootstrap-$(date +%Y%m%d-%H%M%S).log"

# the copy in $INSTALL_DIR (blackarch-update), or the clone of a first install
INSTALLED=0
COMMAND=./bootstrap.sh
if [ "$SCRIPT_DIR" = "$INSTALL_DIR" ]; then INSTALLED=1; COMMAND=blackarch-update; fi

. "$SCRIPT_DIR/common/functions.sh"
. "$SCRIPT_DIR/steps/repositories.sh"

# ---------------------------------------------------------------------------
# checks: the modules do not repeat them

preflight() {
  if [ ! -f /etc/arch-release ] || ! command -v pacman >/dev/null; then
    die "This does not look like Arch Linux (/etc/arch-release or pacman is missing)"
  fi
  [ "$(id -u)" -ne 0 ] ||
    die "Run it as your regular user, not as root or with sudo (yay and makepkg refuse to run as root): $COMMAND"
  command -v sudo >/dev/null ||
    die "Sudo is missing: as root, run pacman -S sudo and give your user sudo rights"
  command -v git >/dev/null || die "Git is missing: sudo pacman -S git"
  # the copy in $INSTALL_DIR updates itself with git: a ZIP from GitHub cannot
  [ -e "$SCRIPT_DIR/.git" ] ||
    die "$SCRIPT_DIR is not a git clone, and it has to be one to update itself: git clone $REPO_URL/blackarch-bootstrap.git"
}

# sudo asks for the password once; this keeps it valid while the script and the modules run
# (builds can take longer than sudo's 5 minutes)
sudo_keepalive() {
  sudo -v || die "Sudo failed: your user needs sudo rights"
  local main_pid=$$
  ( while kill -0 "$main_pid" 2>/dev/null; do sudo -n -v 2>/dev/null || true; sleep 60; done ) \
    >/dev/null 2>&1 &
  KEEPALIVE_PID=$!
}

# ---------------------------------------------------------------------------

run_module() {   # NAME
  local name=$1 code=0
  echo
  msg "Module $name"
  echo "$name ($(version_of "$MODULES_DIR/$name"))" >> "$REPORT"
  COMMON="$INSTALL_DIR/common/functions.sh" REPORT="$REPORT" "$MODULES_DIR/$name/install.sh" || code=$?
  case $code in
    0) ;;
    2) FAILED=1 ;;
    *) FAILED=1; report "STOPPED: The module stopped with code $code"; return 1 ;;
  esac
}

# the report, for people: what went well is only counted
summary() {
  awk '
    function total() { if (done) print "  - " done " steps done"; done = 0 }
    /^  - (WARNING|FAILED|STOPPED): / { print; next }
    /^  - / { done++; next }
    { total(); print }
    END { total() }' "$REPORT"
}

main() {
  local module
  msg "BlackArch with Openbox (log: $LOG_FILE)"
  sudo_keepalive

  install_self
  # the downloads go first: a missing network shows up now, with the system as it was
  for module in "${MODULES[@]}"; do get_module "$module"; done
  put "$INSTALL_DIR/usr/local/bin/blackarch-update" /usr/local/bin/blackarch-update
  for module in "${MODULES[@]}"; do
    run_module "$module" || break
  done
  kill "$KEEPALIVE_PID" 2>/dev/null || true

  echo
  if [ "$FAILED" -eq 0 ]; then
    msg "Done"
  else
    printf '%s==> WARNING:%s finished with errors: see the FAILED lines, and run %s again\n' \
      "$C_Y" "$C_0" "$COMMAND" >&2
  fi
  summary
  echo
  if [ "$INSTALLED" -eq 0 ]; then
    echo "blackarch-bootstrap is now in $INSTALL_DIR: $SCRIPT_DIR can be deleted."
    [ "$FAILED" -eq 1 ] || echo "Reboot (sudo reboot) and type your user name ($(id -un)) on the login screen."
  fi
  echo "Log: $LOG_FILE"
  exit "$FAILED"
}

preflight
mkdir -p "$LOG_DIR"
# what the last run did, one line for each thing: tests/ shows it while it runs
REPORT="${STATE_DIR}/report"
echo blackarch-bootstrap > "$REPORT"
self_update
# without pipefail here: the exit code is main's
set +o pipefail
{ set -o pipefail; main; } 2>&1 | tee -a "$LOG_FILE"
exit "${PIPESTATUS[0]}"
