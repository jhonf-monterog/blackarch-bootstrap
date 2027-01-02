# shellcheck shell=bash disable=SC2154  # bootstrap.sh has the variables
#
# repositories.sh - this repository and the modules in $MODULES_DIR (not run on its own).

# git in $MODULES_DIR, where the repositories belong to root
rgit() { sudo git "$@"; }
# readable by everyone, writable only by root (whatever the umask)
readable() { sudo chmod -R go-w,a+rX "$1"; }
version_of() { rgit -C "$1" log -1 --format='%h %s'; }

# the copy in $INSTALL_DIR updates itself first: if it changed, the new version goes on.
# Runs before anything else, so a missing network stops it with nothing changed
self_update() {
  [ "$INSTALLED" -eq 1 ] || return 0
  if [ -z "${BOOTSTRAP_SELF_UPDATED:-}" ]; then
    msg "Updating blackarch-bootstrap"
    sudo -v || die "Sudo failed: your user needs sudo rights"
    rgit -C "$INSTALL_DIR" fetch --quiet ||
      die "Could not download from the repository of blackarch-bootstrap: the system was not changed. Check the network and run $COMMAND again"
    local before
    before="$(rgit -C "$INSTALL_DIR" rev-parse HEAD)"
    if ! rgit -C "$INSTALL_DIR" merge --ff-only --quiet '@{u}'; then
      warn "Repository $INSTALL_DIR could not be updated (local changes? see: sudo git -C $INSTALL_DIR status): this version goes on"
      return 0
    fi
    if [ "$(rgit -C "$INSTALL_DIR" rev-parse HEAD)" != "$before" ]; then
      readable "$INSTALL_DIR"
      info "new version: running it"
      export BOOTSTRAP_SELF_UPDATED=1
      reexec "$INSTALL_DIR/bootstrap.sh"
    fi
  fi
  result "Repository $INSTALL_DIR"
}

# a clone made with SSH downloads with the keys of its user, and root, who updates the copy in
# $INSTALL_DIR, does not have them: git@github.com:USER/REPO.git -> https://github.com/USER/REPO.git
use_https() {   # DIRECTORY
  local url
  url="$(rgit -C "$1" remote get-url origin 2>/dev/null)" || return 0
  case $url in
    ssh://*) url="${url#ssh://}"; url="https://${url#*@}" ;;
    *://* | /* | .*) return 0 ;;
    *@*:*) url="${url#*@}"; url="https://${url%%:*}/${url#*:}" ;;
    *) return 0 ;;
  esac
  rgit -C "$1" remote set-url origin "$url"
}

# this repository in $INSTALL_DIR, owned by root and not writable by others:
# blackarch-update runs it, and the clone it was run from can be deleted
install_self() {
  [ "$INSTALLED" -eq 0 ] || return 0
  msg "Copying blackarch-bootstrap to $INSTALL_DIR"
  sudo rm -rf "$INSTALL_DIR.new"
  sudo cp -a "$SCRIPT_DIR/." "$INSTALL_DIR.new"
  sudo chown -R root:root "$INSTALL_DIR.new"
  readable "$INSTALL_DIR.new"
  use_https "$INSTALL_DIR.new"
  sudo rm -rf "$INSTALL_DIR"
  sudo mv "$INSTALL_DIR.new" "$INSTALL_DIR"
  info "$(version_of "$INSTALL_DIR")"
  result "Repository $INSTALL_DIR"
}

# the branch of the repositories was master before: a clone from then goes on with main
use_main() {   # DIRECTORY
  [ "$(rgit -C "$1" branch --show-current)" = master ] || return 0
  rgit -C "$1" fetch --quiet --prune || return
  rgit -C "$1" show-ref --verify --quiet refs/remotes/origin/main || return 0
  rgit -C "$1" branch --quiet --set-upstream-to=origin/main master &&
    rgit -C "$1" branch --move master main &&
    rgit -C "$1" remote set-head origin main
}

# clone a module, or bring its clone to the current version, with its submodules.
# The system is not touched: that is what running the module does
get_module() {   # NAME
  local name=$1 dir="$MODULES_DIR/$1" path paths
  if [ -d "$dir/.git" ]; then
    msg "Updating $name"
    { use_main "$dir" && rgit -C "$dir" pull --ff-only --quiet; } ||
      die "Could not update $dir: the system was not changed. Check the network and local changes (sudo git -C $dir status)"
  elif [ -e "$dir" ]; then
    die "$dir exists and is not a git clone: move it away"
  else
    msg "Downloading $name into $dir"
    rgit clone --quiet "$REPO_URL/$name.git" "$dir" ||
      die "Could not clone $REPO_URL/$name.git: the system was not changed. Check the network"
  fi
  readable "$dir"
  [ -x "$dir/install.sh" ] || die "File $dir/install.sh is missing"
  info "$(version_of "$dir")"
  result "Repository $dir"
  [ -f "$dir/.gitmodules" ] || return 0
  rgit -C "$dir" submodule sync --quiet
  mapfile -t paths < <(git config --file "$dir/.gitmodules" --get-regexp '\.path$' | cut -d ' ' -f 2)
  for path in "${paths[@]}"; do
    rgit -C "$dir" submodule update --init --quiet -- "$path" ||
      die "Could not download $dir/$path: the system was not changed. Check the network"
    readable "$dir/$path"
    result "Repository $dir/$path"
  done
}
