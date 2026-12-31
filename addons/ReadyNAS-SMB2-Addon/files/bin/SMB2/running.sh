#!/bin/bash
# FrontView runs this as admin, which may not read other accounts' /proc/*/exe, so look at the command line
. ${SMB2_BASE:-/etc/frontview/addons/bin/SMB2}/common.sh
for p in `pidof smbd`; do
  case "`tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null`" in "$NEW "*) exit 0 ;; esac
done
exit 1
