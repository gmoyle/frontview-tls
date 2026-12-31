#!/bin/bash
# While SMB2 is on: pick up share, user and password changes made in FrontView, and restart the server if it has died.
. ${SMB2_BASE:-/etc/frontview/addons/bin/SMB2}/common.sh
while sleep ${SMB2_WAIT:-10}; do
  for f in "$SHARES" $STOCKPASS $STOCKCONF $UNIXUSERS /etc/group $SONOS $FAST; do
    if [ "$f" -nt "$CONF" ]; then
      $P/genconf.sh && kill -HUP `pids_of $NEW` 2>/dev/null && say "updated from FrontView"
      break
    fi
  done
  if [ -z "`pids_of $NEW`" ]; then
    say "server was not running; starting it again"
    $P/start.sh
  fi
done
