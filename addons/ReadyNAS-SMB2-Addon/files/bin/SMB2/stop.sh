#!/bin/bash
# Turn SMB2 off and give file sharing back to the original Samba.
. ${SMB2_BASE:-/etc/frontview/addons/bin/SMB2}/common.sh
w=`watcher_pid`
[ -n "$w" ] && kill $w 2>/dev/null
rm -f $WATCHPID
stop_prog $NEW || exit 1
start_stock
say "stopped"
exit 0
