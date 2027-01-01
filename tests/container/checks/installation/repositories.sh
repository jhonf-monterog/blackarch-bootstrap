#!/usr/bin/env bash
#
# The repositories in /opt and the command that updates them.

. /test/common/functions.sh

is_repository() { git -C "$1" log -1; }
belongs_to_root() { ! find "$1" ! -user root | grep .; }
only_its_owner_writes() { ! find "$1" -perm /022 ! -type l | grep .; }
for repo in blackarch-bootstrap blackarch-packages-installer blackarch-openbox-installer; do
  check "Repository /opt/$repo is a git clone" is_repository "/opt/$repo"
  check "Repository /opt/$repo belongs to root" belongs_to_root "/opt/$repo"
  check "Only root can write in /opt/$repo" only_its_owner_writes "/opt/$repo"
done

check "The command blackarch-update is installed" test -x /usr/local/bin/blackarch-update
check "The menu has blackarch-update" grep blackarch-update /etc/xdg/openbox/menu.xml
