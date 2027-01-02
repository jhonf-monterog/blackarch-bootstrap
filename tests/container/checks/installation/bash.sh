#!/usr/bin/env bash
#
# The configuration of bash.

. /test/common/functions.sh

# shellcheck disable=SC2016  # the bash of tester reads the variable
prompt() { as_tester 'echo "$PS1"' | grep --fixed-strings '\H'; }
check "Bash has the BlackArch prompt" prompt

# a script, cron or "ssh HOST COMMAND" have no terminal, and so no colors: bash says nothing
silent() { ! env --unset=TERM runuser --login tester --command true 2>&1 | grep .; }
check "Bash starts without messages when there is no terminal" silent

reads_the_one_of_the_user() {
  as_tester "echo 'alias of_the_user=true' > ~/.bashrc.local; bash -ic 'alias of_the_user'; rm ~/.bashrc.local" | grep "of_the_user='true'"
}
check "Bash reads .bashrc.local" reads_the_one_of_the_user
