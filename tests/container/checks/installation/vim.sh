#!/usr/bin/env bash
#
# vim and its plugins.

. /test/common/functions.sh

clipboard() { vim --version | grep +clipboard; }
check "Vim has the clipboard" clipboard

plugin() { ls "/home/tester/.vim/bundle/$1/"*; }
while read -r plugin; do
  check "Vim has the plugin $plugin" plugin "$plugin"
done < <(sed --quiet "s|^Plug '[^/]*/\([^']*\)'.*|\1|p" /home/tester/.vimrc)

opens() {   # FILE CONTENT
  echo "$2" > "$1"
  ! as_tester "timeout 30 script --quiet --command 'vim -i NONE +quit $1' /dev/null" |
    grep -E "E[0-9]+:|Press ENTER|Error|libclang"
}
check "Vim opens Python files without errors" opens /tmp/test.py "import os"
check "Vim opens C files without errors" opens /tmp/test.c "int main;"

reads_the_one_of_the_user() {
  as_tester "echo 'let g:of_the_user = 1' > ~/.vimrc.local
    vim -es -i NONE -u ~/.vimrc -c 'redir! > /tmp/vim' -c 'echo g:of_the_user' -c 'redir END' -c 'qa!'; rm ~/.vimrc.local"
  grep 1 /tmp/vim
}
check "Vim reads .vimrc.local" reads_the_one_of_the_user
