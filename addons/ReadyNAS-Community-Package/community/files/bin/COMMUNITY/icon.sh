#!/bin/bash
# Keeps the ReadyNAS icon in Windows' Network folder, and makes it open FrontView in current browsers.
# "apply" sets it up, "undo" takes it out, "announce" is run every 2 minutes.
. /etc/frontview/addons/bin/COMMUNITY/common.sh
U=/usr/sbin/upnpd; B=$D/icon; CRON=/etc/cron.d/readynas-community; T=/usr/sbin/upnpd.ce
restart_upnp() {
  start-stop-daemon -K -p /var/run/upnpd-eth0.pid -n upnpd -R 5 >/dev/null 2>&1
  grep -q '^UPNP=1' /etc/default/services && start-stop-daemon -q -S -b -p /var/run/upnpd-eth0.pid --exec $U eth0
}
case "$1" in
announce)
  ip=`ifconfig eth0 2>/dev/null | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p'`
  [ -n "$ip" ] || exit 1
  perl $D/remind.pl $ip; perl $D/announce.pl $ip ;;
apply)
  # The icon's address changes from https, which current browsers refuse here, to http, which leads to port 8443.
  # Only the exact program from RAIDiator 4.1.16 is changed.
  if [ "`sum $U`" = 4953ea5e9c9496d1753989be9a924130 ]; then
    mkdir -p $B; chmod 700 $B; cp -p $U $B/upnpd; cp -p $U $T
    perl -e 'undef $/; open F,$ARGV[0]; binmode F; $_=<F>; close F; s{https://%s/admin/\0}{http://%s/admin/\0\0} or exit 1; open F,">$ARGV[0]"; binmode F; print F $_; close F' $T
    if [ "`sum $T`" = 517546065d30da7a7816fbda424cd790 ]; then mv -f $T $U; restart_upnp; else rm -f $T; rm -rf $B; fi
  fi
  printf '# Community Edition: keep the ReadyNAS icon in Windows\n*/2 * * * * root %s/icon.sh announce >/dev/null 2>&1\n' $D > $CRON
  chown root:root $CRON; chmod 644 $CRON ;;
undo)
  rm -f $CRON
  if [ -f $B/upnpd ] && [ "`sum $U`" = 517546065d30da7a7816fbda424cd790 ]; then
    cp -p $B/upnpd $T && mv -f $T $U && restart_upnp
  fi
  rm -rf $B ;;
esac
exit 0
