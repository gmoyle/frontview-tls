#!/bin/bash
# Adds the light page at /lite/. Run as root from this folder. "install.sh remove" takes it out. Nothing else is changed.
U=/etc/frontview/addons/ui/LITE
H=/etc/frontview/apache/addons/LITE.conf
die() { echo "NOT INSTALLED: $*"; exit 1; }
cd "`dirname $0`" || exit 1
[ "`id -u`" = 0 ] || die "run this as root"
if [ "$1" = remove ]; then rm -rf $U; rm -f $H; killall -USR1 apache-ssl; echo REMOVED; exit 0; fi
md5sum -c MD5SUMS >/dev/null 2>&1 || die "a file is damaged; copy the package again"
perl -c files/LITE/status.pl 2>/dev/null || die "the status script has an error"
umask 022
mkdir -p $U && cp -f files/LITE/* $U/ || die "copying failed"
chown -R admin:admin $U; chmod 755 $U $U/status.pl; chmod 644 $U/index.html
cp -f files/LITE.conf $H
/usr/sbin/apache-ssl -t -f /etc/frontview/apache/httpd.conf >/dev/null 2>&1 || { rm -f $H; rm -rf $U; die "FrontView's web server refused the new settings; they have been taken out"; }
killall -USR1 apache-ssl
echo INSTALLED
