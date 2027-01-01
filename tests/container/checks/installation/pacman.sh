#!/usr/bin/env bash
#
# pacman, the BlackArch repository and yay.

. /test/common/functions.sh

check "Pacman has the BlackArch repository" grep '^\[blackarch\]' /etc/pacman.conf

second_server() { [ "$(pacman-conf --repo blackarch Server | wc -l)" -ge 2 ]; }
check "Pacman has a second BlackArch server, for when the first one does not answer" second_server

check "Yay works" as_tester "yay --version"
check "Pacman writes in colour, like the ISO" grep -x Color /etc/pacman.conf
check "Pacman has the repository of 32-bit libraries, like the ISO" grep -x "\[multilib\]" /etc/pacman.conf

refuses() { ! pacman -S --noconfirm "$1"; }
check "Pacman refuses to install an isolated tool" refuses a2sv

says_it_before_asking() {
  local screen
  screen="$(timeout 30 script -qec "pacman -S a2sv" /dev/null)"
  echo "$screen"
  [[ $screen == *"cannot be installed with pacman"* && $screen != *Proceed* ]]
}
check "Pacman says it before asking, in a terminal" says_it_before_asking

not_in_the_system() { ! pacman -Q "$1"; }
check "The isolated tool is not in the system" not_in_the_system a2sv
check "Python 2 is not in the system" not_in_the_system python2
