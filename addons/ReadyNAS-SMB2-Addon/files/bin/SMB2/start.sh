#!/bin/bash
# Turn SMB2 on: hand the file sharing ports from the original Samba to the new one.
# Safe to run again while it is already on (FrontView does this when the network returns).
. ${SMB2_BASE:-/etc/frontview/addons/bin/SMB2}/common.sh
umask 022
mkdir -p $P/var/locks
$P/genconf.sh || exit 1
grep -q '^admin:' $PASSDB 2>/dev/null || { say "not started: FrontView's admin has no file sharing password"; exit 1; }

if listening; then
  kill -HUP `pids_of $NEW` 2>/dev/null
else
  up=0
  for try in 1 2 3 4 5; do
    stop_prog $NEW
    stop_prog $STOCK
    $NEW -D -s $CONF </dev/null >/dev/null 2>&1
    for i in 1 2 3 4 5; do
      sleep 1
      listening && { up=1; break; }
    done
    [ $up = 1 ] && break
    say "attempt $try: ports not free yet"
  done
  if [ $up != 1 ]; then
    stop_prog $NEW
    start_stock
    say "failed to start; original Samba restored"
    exit 1
  fi
  say "started"
fi

if [ -z "`watcher_pid`" ]; then
  start-stop-daemon -S -b -m -q -p $WATCHPID -x $P/watch.sh
fi
exit 0
