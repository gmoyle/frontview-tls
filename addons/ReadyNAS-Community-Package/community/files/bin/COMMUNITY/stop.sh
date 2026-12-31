#!/bin/bash
# Closes port 8443 and sends browsers back to FrontView's original address.
. /etc/frontview/addons/bin/COMMUNITY/common.sh
unredirect
rm -f $VHOST
web_ok && web_reload
# Only the listener is stopped, so the page that asked for this still gets its answer
running && kill `cat $PID`
rm -f $PID
exit 0
