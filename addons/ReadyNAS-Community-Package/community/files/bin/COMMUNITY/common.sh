# Shared settings for the Community Edition scripts
PATH=/sbin:/bin:/usr/sbin:/usr/bin; export PATH
D=/etc/frontview/addons/bin/COMMUNITY
PORT=8443; [ -f $D/port ] && PORT=`cat $D/port`
PID=/var/run/frontview-tls-lan.pid
VHOST=/etc/frontview/apache/addons/COMMUNITY_TLS.conf
VIRTUAL=/etc/frontview/apache/Virtual.conf
HTTPD=/etc/frontview/apache/httpd.conf
DIALOG=/frontview/ui/resource/js/dialog.js
INDEX=/frontview/ui/resource/html/index.html
web_ok() { /usr/sbin/apache-ssl -t -f $HTTPD >/dev/null 2>&1; }
web_reload() { killall -USR1 apache-ssl 2>/dev/null; return 0; }
sum() { md5sum < $1 | cut -c1-32; }
# Replaces a file's contents but keeps its owner and permissions
put() { cat "$1" > "$2" && rm -f "$1"; }
running() { [ -f $PID ] && [ "`readlink /proc/$(cat $PID)/exe 2>/dev/null | sed 's/ (deleted)//'`" = $D/frontview-tls-lan ]; }
# Takes our two lines back out of the port 80 settings
unredirect() { sed -i '/# Next line added by Community Edition/{N;d;}' $VIRTUAL; }
