#!/usr/bin/env bash
#
# That the nine repositories fit together.

. /test/common/functions.sh
cd "$REPOSITORIES" || exit
LIB=blackarch-packages-installer/opt/apps/.lib
MODULES=(blackarch-packages-installer blackarch-openbox-installer)

none() { ! grep .; }   # fails, and shows them, if it reads any line

# 1. The modules

contract() {   # MODULE
  # shellcheck disable=SC2016
  test -x "$1/install.sh" && grep --fixed-strings '. "${COMMON:?' "$1/install.sh"
}
for module in "${MODULES[@]}"; do check "blackarch-bootstrap can run $module" contract "$module"; done

# test.sh installs everything, so GitHub runs it when what installs changes
tested() { test -f "$1/.github/workflows/test.yml"; }
for repository in blackarch-bootstrap "${MODULES[@]}"; do check "GitHub runs test.sh when $repository changes" tested "$repository"; done

in_order() { diff <(printf '%s\n' "${MODULES[@]}") <(sed --quiet 's/^MODULES=(\(.*\))$/\1/p' blackarch-bootstrap/bootstrap.sh | tr ' ' '\n'); }
check "blackarch-bootstrap runs the two modules" in_order

functions_of() { sed --quiet --regexp-extended 's/^([a-z_]+)\(\).*/\1/p' "$@" | sort; }   # FILE...
repeated() {
  functions_of blackarch-bootstrap/{bootstrap.sh,common/*.sh,steps/*.sh} "${MODULES[@]/%//install.sh}" \
    blackarch-{packages,openbox}-installer/steps/*.sh | uniq --repeated | none
}
check "No function is written twice" repeated

# 2. The configurations

submodules() {
  local file=blackarch-openbox-installer/.gitmodules
  diff <(printf '../%s.git\n' blackarch-config-*) <(git config --file "$file" --get-regexp '\.url$' | cut -d ' ' -f 2 | sort)
}
check "blackarch-openbox-installer has the six configurations" submodules

# what is installed is the version of each configuration that the installer has, and what is
# checked here is the last one. When a configuration changes, the installer has to take it
last_versions() {
  local name
  for name in blackarch-config-*; do
    [ "$(git -C blackarch-openbox-installer rev-parse "HEAD:configs/$name")" = "$(git -C "$name" rev-parse HEAD)" ] ||
      echo "$name: blackarch-openbox-installer has a version that is not the last one"
  done | none
}
if [[ ${CHANGED:-} = blackarch-config-* ]] && ! last_versions >/dev/null; then
  # GitHub checks the configuration that has just changed: the installer takes it after this
  warn "blackarch-openbox-installer does not have the last version of $CHANGED yet"
else
  check "blackarch-openbox-installer has the last version of each configuration" last_versions
fi

only_its_files() {
  for directory in blackarch-config-*; do
    git -C "$directory" ls-files | grep --invert-match --extended-regexp '^(etc|usr|home|scripts|\.github)/|^(README\.md|LICENSE|\.gitignore)$' |
      sed "s|^|$directory/|"
  done | none
}
check "The configurations have their files as they go in the system" only_its_files

same_file() {
  for directory in blackarch-config-*; do git -C "$directory" ls-files etc usr home; done | sort | uniq --repeated | none
}
check "No file of the system comes from two configurations" same_file

values() { grep --recursive --no-filename --only-matching --extended-regexp "$1" blackarch-config-{gtk,x11}/etc | sed 's/.*[=: ]//' | tr -d "'\"" | sort --unique; }
same_pointer() { [ "$(values '(cursor-theme(-name)?|Xcursor\.theme)[=: ]+.*')" = Adwaita-small ] && [ "$(values '(cursor(-theme)?-size|Xcursor\.size)[=: ]+.*')" = 18 ]; }
check "Every program has the same mouse pointer" same_pointer

font() {
  grep --recursive --line-number --extended-regexp 'font-name *=' blackarch-config-gtk/etc | grep --invert-match 'Terminus (TTF) 14' | none &&
    xmllint --xpath '//*[local-name()="font"]/*[local-name()="name" or local-name()="size"]/text()' blackarch-config-openbox/etc/xdg/openbox/rc.xml |
    sort --unique | paste --serial --delimiters , | grep --line-regexp '14,Terminus (TTF)'
}
check "Every program has the same font" font

# 3. The tools

columns() { awk -F '\t' '!/^#/ && (NF != 7 || $7 == "" || ($5 == "") == ($6 == "")) || seen[$1]++ && !/^#/' "$LIB/catalog.tsv" | none; }
check "Every tool of the catalog is complete and is only once" columns

pages() {
  diff <(awk -F '\t' '!/^#/ { print $7 }' "$LIB/catalog.tsv" | tr ' ' '\n' | sort | uniq --count | awk '{ print $2, $1 }') \
    <(grep --count '|✅' blackarch-packages-installer/tools/*.md | sed 's|.*/||; s|\.md:| |' | sort)
}
check "The list of tools is the one of the catalog" pages

menu() {
  python3 -I blackarch-config-openbox/scripts/menu.py "$LIB/catalog.tsv" > /tmp/menu.xml && xmllint --noout /tmp/menu.xml &&
    diff <(grep --only-matching '/opt/apps/[^/]*' /tmp/menu.xml | sort --unique) <(awk -F '\t' '!/^#/ { print "/opt/apps/" $1 }' "$LIB/catalog.tsv" | sort)
}
check "The menu has every tool of the catalog" menu

build() {
  python3 -I blackarch-packages-installer/scripts/build.py "$LIB/catalog.tsv" /tmp/apps &&
    cat /tmp/apps/*/run.sh | grep --count '^TOOL=' && shellcheck --exclude SC1091,SC2034 /tmp/apps/sqlmap/run.sh
}
check "The directories of the tools can be made" build

# 4. The documentation

links() {
  local file link
  for file in */README.md; do
    grep --only-matching --perl-regexp '\]\(\K(?!https?:|#)[^)#]+' "$file" | while read -r link; do
      [ -e "${file%/*}/$link" ] || echo "$file: $link"
    done
  done | none
}
check "Every link of the README.md files has its file" links
