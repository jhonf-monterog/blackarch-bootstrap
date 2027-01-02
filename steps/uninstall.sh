# shellcheck shell=bash disable=SC2154  # bootstrap.sh has the variables
#
# uninstall.sh - leaves the computer as it was before the installation (not run on its own).

ask_first() {
  local answer=""
  cat <<END
This removes BlackArch with Openbox: the desktop, the BlackArch tools and the packages that were
not here before. Your files stay, and the ones that were replaced are put back.

END
  read -r -p "Write yes to go on: " answer || true
  echo
  [ "$answer" = yes ]
}

# what was changed by hand is copied first, and what the user took back stays
remove_files() {
  local path directory
  while read -r path; do
    if ! exists "$path" || taken_back "$path"; then continue; fi
    if ! same "$KEPT/installed$path" "$path"; then keep_copy "$path"; fi
    as_owner "$path" rm -f "$path" || die "File $path: it could not be deleted"
    result "Removal of $path"
  done < <(installed_files)
  # and the directories that are left empty, except the ones of a package
  while read -r directory; do
    while [ -d "$directory" ] && ! pacman -Qqo "$directory" >/dev/null 2>&1 &&
      as_owner "$directory" rmdir "$directory" 2>/dev/null; do
      directory="$(dirname "$directory")"
    done
  done < <(installed_files | sed 's|/[^/]*$||' | sort -ur)
}
installed_files() { find "$KEPT/installed" \( -type f -o -type l \) -printf '/%P\n' | sort; }

# the first copy of each path that was there before (a list without the third column is of the first
# version, which did not write it)
put_files_back() {
  local run path
  while read -r run path; do
    taken_back "$path" || put_back "$run" "$path"
  done < <(awk -F '\t' '$3 != "changed" && !seen[$2]++ { print $1, $2 }' "$KEPT/copies.tsv" 2>/dev/null)
}

uninstall() {
  local i module
  [ "$INSTALLED" -eq 1 ] || die "Run the installed one: blackarch-update --uninstall"
  [ -d "$KEPT/installed" ] || die "What this installed is not written down yet: run blackarch-update once, and then this"
  if ! ask_first; then echo "Nothing was changed."; return 0; fi
  sudo_keepalive
  msg "Files"
  remove_files
  put_files_back
  # in the opposite order: the packages go last
  for ((i = ${#MODULES[@]} - 1; i >= 0; i--)); do
    module=${MODULES[i]}
    echo "$module" >> "$REPORT"
    COMMON="$INSTALL_DIR/common/functions.sh" REPORT="$REPORT" "$MODULES_DIR/$module/uninstall.sh" 9<&- || FAILED=1
  done
  kill "$KEEPALIVE_PID" 2>/dev/null || true
  [ "$FAILED" -eq 0 ] || die "Something could not be removed: see the lines above, and run it again: $INSTALL_DIR/bootstrap.sh --uninstall"

  echo blackarch-bootstrap >> "$REPORT"
  for module in blackarch-bootstrap "${MODULES[@]}"; do sudo rm -rf "${MODULES_DIR:?}/$module"; done
  result "Removal of the repositories of $MODULES_DIR"
  echo
  if grep -q "changed$" "$KEPT/copies.tsv" 2>/dev/null; then
    sudo find "$KEPT" -mindepth 1 -maxdepth 1 ! -name 'copies*' -exec rm -rf {} +
    echo "What you had changed by hand is in $KEPT/copies. Delete that directory when you do not need it."
  else
    sudo rm -rf "$KEPT"
  fi
  rm -rf "$STATE_DIR"
  echo "Everything was removed. Reboot to end: sudo reboot"
}
