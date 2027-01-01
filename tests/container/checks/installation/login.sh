#!/usr/bin/env bash
#
# The configuration of the login screen. checks/desktop/login.sh opens it.

. /test/common/functions.sh

check "The login screen is enabled" systemctl is-enabled lxdm.service
check "The login screen starts openbox" \
  grep '^session=/usr/bin/openbox-session' /etc/lxdm/lxdm.conf

greeter() { test -x "$(sed --quiet 's/^greeter=//p' /etc/lxdm/lxdm.conf)"; }
check "The program that shows the login screen is installed" greeter
