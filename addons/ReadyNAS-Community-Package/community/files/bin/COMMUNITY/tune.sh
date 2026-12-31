#!/bin/bash
# "apply" makes FrontView's own pages answer faster and adds the badge; "undo" takes exactly that back out.
# Each change is skipped if the file is not the one from RAIDiator 4.1.16, so an edited NAS is left alone.
. /etc/frontview/addons/bin/COMMUNITY/common.sh
B=$D/original; T=/tmp/ce-tune.$$
case "$1" in
apply)
  mkdir -p $B; chmod 700 $B
  if [ `grep -cE '^(StartServers|MinSpareServers|MaxSpareServers) 1$' $HTTPD` = 3 ]; then
    n=6; m=8; [ `awk '/^MemTotal/ { print $2 }' /proc/meminfo` -lt 500000 ] && n=3 && m=4
    cp -p $HTTPD $B/httpd.conf
    sed "s/^StartServers 1\$/StartServers $n/;s/^MinSpareServers 1\$/MinSpareServers $n/;s/^MaxSpareServers 1\$/MaxSpareServers $m/" $HTTPD > $T && put $T $HTTPD
    web_ok && touch $B/workers || { cp -p $B/httpd.conf $HTTPD; }
  fi
  if [ "`sum $DIALOG`" = 47a56cefa45ada5959066ca151c54ab2 ]; then
    cp -p $DIALOG $B/dialog.js
    awk 'NR==3571 { print "// Asked once per page load: the answer cannot change while the page is open"; print "var cachedBrowserLanguage = null;"; print "" }
      NR==3573 { print "   if ( cachedBrowserLanguage ) { return cachedBrowserLanguage; }" }
      NR==3583 { print "             cachedBrowserLanguage = bl;" } { print }' $DIALOG > $T && put $T $DIALOG
    sum $DIALOG > $B/dialog.after
  fi
  if ! grep -q fv-community $INDEX && [ `grep -c '</body>' $INDEX` = 1 ]; then
    cp -p $INDEX $B/index.html
    sed "s/8443/$PORT/g" $D/header.html > $T.h
    awk -v h=$T.h '/<\/body>/ { while ((getline l < h) > 0) print l } { print }' $INDEX > $T && put $T $INDEX; rm -f $T.h
    sum $INDEX > $B/index.after
  fi ;;
undo)
  if [ -f $B/workers ]; then
    sed 's/^\(StartServers\|MinSpareServers\|MaxSpareServers\) [3468]$/\1 1/' $HTTPD > $T && put $T $HTTPD
  fi
  # A page changed by something else since then is left as it is
  [ -f $B/dialog.after ] && [ "`sum $DIALOG`" = "`cat $B/dialog.after`" ] && cat $B/dialog.js > $DIALOG
  [ -f $B/index.after ] && [ "`sum $INDEX`" = "`cat $B/index.after`" ] && cat $B/index.html > $INDEX
  rm -rf $B ;;
esac
exit 0
