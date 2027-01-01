#!/usr/bin/env bash
#
# The file manager.

. /test/common/functions.sh

export DISPLAY=:1

file_manager() { as_tester "DISPLAY=:1 timeout 25 pcmanfm" & window pcmanfm && pkill pcmanfm; }
check "The file manager opens" file_manager
