# shellcheck shell=bash disable=SC2154  # bootstrap.sh has the variables
#
# copies.sh - gives back the files of the user that were replaced (not run on its own).

# the runs that made a copy of each path, one line for each path: RUN PATH
first_copies() { awk -F '\t' '!seen[$2]++' "$KEPT/copies.tsv" 2>/dev/null || true; }
last_copies() { { tac "$KEPT/copies.tsv" 2>/dev/null || true; } | awk -F '\t' '!seen[$2]++'; }

put_back() {   # RUN PATH
  { as_owner "$2" mkdir -p "$(dirname "$2")" && sudo rm -rf -- "$2" && sudo cp -a -- "$KEPT/copies/$1$2" "$2"; } ||
    die "Your $2: it could not be put back. Its copy is $KEPT/copies/$1$2"
  result "Your $2, from before $1"
}

# without paths, it shows the ones that there are. What is put back is not replaced again
restore() {   # [PATH]...
  local copies run path
  copies="$(last_copies)"
  if [ -z "$copies" ]; then echo "No file of yours was replaced."; return 0; fi
  if [ $# -eq 0 ]; then
    printf 'These files of yours were replaced. To put one back: %s --restore FILE\n\n' "$COMMAND"
    cut -f 2 <<< "$copies" | sort
    return 0
  fi
  for path; do
    path="$(realpath --no-symlinks -- "$path")"
    run="$(awk -F '\t' -v path="$path" '$2 == path { print $1 }' <<< "$copies")"
    [ -n "$run" ] || die "There is no copy of $path. To see the ones that there are: $COMMAND --restore"
    put_back "$run" "$path"
    grep -qxF -- "$path" "$KEPT/yours" 2>/dev/null || echo "$path" | sudo tee -a "$KEPT/yours" >/dev/null
  done
  echo "Updates will not replace them again. To have the ones of BlackArch, delete yours and update."
}
