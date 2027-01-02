#!/usr/bin/env bash
#
# The rules that every repository follows. Its argument is the directory of one.

. /test/common/functions.sh
cd "$1" || exit
NAME="$(basename "$1")"

# what other people wrote stays as they wrote it
OTHERS='^home/\.vim/|^opt/apps/\.lib/files/|/Adwaita-small/'
mapfile -t files < <(git ls-files | grep --invert-match --extended-regexp "$OTHERS")
# the text files, and the programs of each language
mapfile -t texts < <(git grep --cached -I --files-with-matches '' -- "${files[@]}")
mapfile -t shells < <(
  for file in "${texts[@]}"; do
    if head -n 1 "$file" | grep --quiet --extended-regexp '^#!.*\b(ba)?sh$|^# shellcheck shell='; then echo "$file"; fi
  done)
mapfile -t pythons < <(printf '%s\n' "${texts[@]}" | grep '\.py$')
mapfile -t xmls < <(printf '%s\n' "${texts[@]}" | grep --extended-regexp '\.(xml|svg|ui)$|/fonts/.*\.conf$')
# the fixes of the packages are pieces of a script: fixes.sh has their variables and stops them
mapfile -t fixes < <(printf '%s\n' "${texts[@]}" | grep '/fixes/')

none() { ! grep .; }   # fails, and shows them, if it reads any line

says_what_it_is() { grep "^# $NAME$" README.md && grep --quiet blackarch-bootstrap README.md; }
check "README.md says what it is" says_what_it_is

shared() {
  local file
  for file in LICENSE .github/SECURITY.md .github/CONTRIBUTING.md; do cmp "$file" "$REPOSITORIES/blackarch-bootstrap/$file" || return; done
}
check "It has the license and the guides of the nine repositories" shared

main_branch() { ! git show-ref --verify --quiet refs/heads/master; }
check "Its branch is main, not master" main_branch

ignores_editors() { grep --fixed-strings --line-regexp .idea/ .gitignore; }
check "The files of the editors are ignored" ignores_editors

leftovers() { git ls-files --cached --ignored --exclude-standard | none; }
check "No file that should be ignored is published" leftovers

check "GitHub runs this check on each change" test -f .github/workflows/lint.yml

# a version of an action can change what it runs, and a commit cannot
fixed_actions() {
  git grep --cached --line-number --extended-regexp 'uses: ' -- .github |
    grep --invert-match --extended-regexp 'uses: (jhonf-monterog/|[^ ]+@[0-9a-f]{40}( |$))' | none
}
check "Every action of GitHub is a commit, and not a version" fixed_actions

clean_lines() { git grep --cached -I --line-number --extended-regexp '[[:blank:]]+$|'$'\r' -- "${texts[@]}" | none; }
check "No line ends with spaces" clean_lines

english() { git grep --cached -I --line-number --perl-regexp '[áéíóúñ¿¡]' -- "${texts[@]}" ':!*.tsv' ':!tools/' ':!tests/container/lint/' | none; }
check "Everything is in English" english

secrets() {
  git grep --cached -I --line-number --extended-regexp \
    'BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{30}|github_pat_|AKIA[0-9A-Z]{16}' -- "${texts[@]}" ':!tests/container/lint/' | none
}
check "No password or key is published" secrets

safe_downloads() {
  git grep --cached -I --line-number --extended-regexp \
    'curl .*(-k|--insecure)\b|--no-check-certificate|sslVerify[= ]+false|SigLevel *= *(Never|Optional TrustAll)' \
    -- "${texts[@]}" ':!*help-flags.txt' ':!tests/container/lint/' | none
}
check "Every download checks who it comes from" safe_downloads

# a file that can be run says with what, and the other way round
runnable() {
  local file mode
  while read -r mode _ _ file; do
    if [ "$(head -c 2 "$file" | tr -d '\0')" = '#!' ]; then
      [ "$mode" = 100755 ] || echo "$file starts with #! and cannot be run"
    else
      [ "$mode" != 100755 ] || echo "$file can be run and does not start with #!"
    fi
  done < <(git ls-files --stage -- "${files[@]}" | grep '^100') | none
}
check "Every program can be run, and nothing else" runnable

if [ ${#shells[@]} -gt 0 ] || [ ${#pythons[@]} -gt 0 ]; then
  short() { wc --lines "${shells[@]}" "${pythons[@]}" | awk '$1 > 200 && $2 != "total"' | none; }
  check "No program has more than 200 lines" short

  explained() {
    local file
    for file in "${shells[@]}" "${pythons[@]}"; do
      head -n 4 "$file" | grep --quiet --extended-regexp '^# [^ ]+ |^"""|^# [A-Z]' || echo "$file"
    done | none
  }
  check "Every program says what it does at its beginning" explained
fi

if [ ${#shells[@]} -gt 0 ]; then
  check "ShellCheck finds nothing in the scripts" \
    shellcheck --external-sources --source-path SCRIPTDIR --exclude SC1091 "${shells[@]}"
fi
if [ ${#fixes[@]} -gt 0 ]; then
  check "ShellCheck finds nothing in the fixes" shellcheck --shell bash --exclude SC2154,SC2164 "${fixes[@]}"
fi
if [ ${#pythons[@]} -gt 0 ]; then
  # mistakes, bugs, old syntax, order of the imports, and functions that do too much
  check "Ruff finds nothing in the Python programs" \
    ruff check --quiet --no-cache --isolated --line-length 120 --select E,F,W,B,C90,I,PLR0912,PLR0915,RUF,SIM,UP "${pythons[@]}"
fi
if [ -d scripts/tests ]; then
  check "Its own tests pass (scripts/tests)" env PYTHONDONTWRITEBYTECODE=1 python -m unittest discover -s scripts/tests
fi
if [ ${#xmls[@]} -gt 0 ]; then check "The XML files are valid" xmllint --noout --nonet "${xmls[@]}"; fi
