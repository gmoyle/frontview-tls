#!/bin/bash
# Opens FrontView to current browsers on port 8443, for this NAS's own network only.
. /etc/frontview/addons/bin/COMMUNITY/common.sh
running && exit 0
umask 077
if [ ! -s $D/private/key.pem ] || [ ! -s $D/private/cert.pem ]; then
  # Every NAS makes its own key. It never leaves the NAS.
  mkdir -p $D/private && cd $D/private || exit 1
  openssl ecparam -name prime256v1 -genkey -noout -out key.new 2>/dev/null || exit 1
  openssl req -new -x509 -sha256 -days 7300 -key key.new -subj "/CN=ReadyNAS `hostname`" -out cert.new 2>/dev/null || exit 1
  [ -s cert.new ] && mv key.new key.pem && mv cert.new cert.pem || exit 1
fi
chown -R 65532:65532 $D/private; chmod 500 $D/private; chmod 400 $D/private/*.pem
umask 022
cat > $VHOST <<V
Listen 127.0.0.1:18079
<VirtualHost 127.0.0.1:18079>
 SSLEngine off
 UseCanonicalName Off
 ServerName https://`hostname`:$PORT
 <Location />
  Order Deny,Allow
  Deny from all
  Allow from 127.0.0.1
 </Location>
</VirtualHost>
V
unredirect
awk -v p=$PORT '{ print } /RewriteEngine on/ && !done { print "  # Next line added by Community Edition"; print "  RewriteRule ^/admin(/.*)?$ https://%{SERVER_NAME}:" p "/admin$1 [R,L]"; done=1 }' $VIRTUAL > /tmp/ce.$$ && put /tmp/ce.$$ $VIRTUAL
if ! web_ok; then $D/stop.sh; exit 1; fi
web_reload
# The web server drops a reload request that arrives while it is still busy with an earlier one. Ask again until it has
# opened its side. This waits in the background, because at startup the web server may not be running yet.
( for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    sleep 15
    [ -f $VHOST ] || break
    netstat -ltn | grep -q '127.0.0.1:18079 ' && break
    web_reload
  done ) >/dev/null 2>&1 </dev/null &
start-stop-daemon --start --background --make-pidfile --pidfile $PID --chdir $D/private --chuid 65532:65532 --exec $D/frontview-tls-lan -- $PORT
for i in 1 2 3 4 5 6 7 8 9 10; do
  netstat -ltn | grep -q "0.0.0.0:$PORT " && running && exit 0
  sleep 1
done
$D/stop.sh
exit 1
