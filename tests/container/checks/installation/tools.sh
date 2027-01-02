#!/usr/bin/env bash
#
# The BlackArch tools.

. /test/common/functions.sh

in_the_menu() { grep -o '/opt/apps/[^ ]*/run.sh' /etc/xdg/openbox/menu.xml | sort -u; }
in_opt_apps() { printf '%s\n' /opt/apps/*/run.sh | sort -u; }
menu_works() { ! comm -23 <(in_the_menu) <(in_opt_apps) | grep .; }
check "Every tool of the menu is in /opt/apps" menu_works
menu_is_complete() { ! comm -13 <(in_the_menu) <(in_opt_apps) | grep .; }
check "Every tool of /opt/apps is in the menu" menu_is_complete

# a tool is installed the first time it is opened
installs() {   # TOOL WHAT_IT_INSTALLS
  as_tester "/opt/apps/$1/run.sh --version"
  test -e "$2"
}
check "An isolated tool installs" installs a2sv /var/lib/apps/envs/a2sv
check "An isolated tool opens" as_tester "/opt/apps/a2sv/run.sh --version"
check "An isolated tool opens by its name" as_tester "a2sv --version"
check "An isolated tool opens by its name with sudo" as_tester "sudo a2sv --version"
# on the desktop (DISPLAY), a tool without a terminal opens one: not when a program talks to it
check "An isolated tool reads what another program sends it" as_tester "echo | DISPLAY=:9 a2sv --version"

# a new version is looked for once a day: as if this one were older and from two days ago
new_version() {
  local env=/var/lib/apps/envs/a2sv/env.txt
  sed -i -E 's/\<a2sv=[^ ]+/a2sv=1-1/' "$env"
  grep -q '\<a2sv=1-1\>' "$env" || return 1
  touch --date "2 days ago" "$env"
  as_tester "/opt/apps/a2sv/run.sh --version" && ! grep '\<a2sv=1-1\>' "$env"
}
check "An isolated tool takes its new version when it opens" new_version

check "A Python library installs" installs jeangrey /var/lib/apps/envs/jeangrey
python_library() { as_tester /opt/apps/jeangrey/run.sh | grep "is loaded"; }
check "A Python library opens a console" python_library
rm -f /home/tester/.python_history

check "A directory tool installs" installs tsh-sctp /usr/share/tsh-sctp
check "A directory tool opens its directory" as_tester "/opt/apps/tsh-sctp/run.sh | grep Makefile"
check "A directory tool opens by its name" as_tester "tsh-sctp | grep Makefile"
check "A directory tool opens by its name with sudo" as_tester "sudo tsh-sctp | grep Makefile"

# run.sh has a function with this name
check "A tool with the name of a shell function installs" installs prepare /var/lib/apps/envs/hashcat-utils

removes() { /opt/apps/prepare/run.sh --remove && [ ! -e /var/lib/apps/envs/hashcat-utils ]; }
check "An isolated tool is removed" removes

shortcuts() {
  ! grep -L "^DIRECTORY=''$" /opt/apps/*/run.sh | cut --delimiter / --fields 4 |
    while read -r tool; do [ -x "/opt/apps/.bin/$tool" ] || echo "$tool"; done | grep .
}
check "Every directory tool has its shortcut" shortcuts
