#!/usr/bin/env bash
#
# The fonts. If one is missing, another one takes its place without any error.

. /test/common/functions.sh

font() { fc-match "$1" | grep "$1"; }
check "The font of openbox is installed" font "Terminus (TTF)"
check "The font of the terminal is installed" font "xos4 Terminus"
