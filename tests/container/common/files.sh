# shellcheck shell=bash
#
# The files of the system that no package has, to know what the installation leaves. Neither the
# lists that pacman makes for the programs when it installs something, nor the links to a file
# that is gone with its package.

without_package() {
  comm -23 <(find /etc /home /opt /root /usr /var/lib \( -type f -o -type l ! -xtype l \) | sort) <(pacman -Qlq | sort) |
    grep --invert-match --extended-regexp '^/(etc/pacman\.d/gnupg|var/lib/(pacman|systemd|lastlog)|usr/share/mime)/|/fonts\.(dir|scale)$|\.cache$|/hwdb\.bin$|/\.cache/'
}
