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
installs() {   # TOOL DIRECTORY
  as_tester "/opt/apps/$1/run.sh --version"
  test -d "$2"
}
check "An isolated tool installs" installs a2sv /var/lib/apps/envs/a2sv
check "An isolated tool opens" as_tester "/opt/apps/a2sv/run.sh --version"
check "An isolated tool opens by its name" as_tester "a2sv --version"
check "An isolated tool opens by its name with sudo" as_tester "sudo a2sv --version"

check "A Python library installs" installs jeangrey /var/lib/apps/envs/jeangrey
python_library() { as_tester /opt/apps/jeangrey/run.sh | grep "is loaded"; }
check "A Python library opens a console" python_library

check "A directory tool installs" installs tsh-sctp /usr/share/tsh-sctp
check "A directory tool opens its directory" as_tester "/opt/apps/tsh-sctp/run.sh | grep Makefile"
check "A directory tool opens by its name" as_tester "tsh-sctp | grep Makefile"
check "A directory tool opens by its name with sudo" as_tester "sudo tsh-sctp | grep Makefile"

shortcuts() {
  ! grep -L "^DIRECTORY=''$" /opt/apps/*/run.sh | cut --delimiter / --fields 4 |
    while read -r tool; do [ -x "/opt/apps/.bin/$tool" ] || echo "$tool"; done | grep .
}
check "Every directory tool has its shortcut" shortcuts
