#!/bin/bash
# Adds the Disk Health page to FrontView. Run as root from this folder. It starts no test and runs nothing in the background.
A=/etc/frontview/addons
H=/etc/frontview/apache/addons/DISKHEALTH.conf
die() { echo "NOT INSTALLED: $*"; exit 1; }
cd "`dirname $0`" || exit 1
[ "`id -u`" = 0 ] || die "run this as root"
[ -f $A/addons.conf ] || die "FrontView add-on list not found"
[ -x /usr/sbin/smartctl ] && grep -q "^admin.*NOPASSWD.*/usr/sbin/smartctl" /etc/sudoers || die "this ReadyNAS does not let FrontView run disk checks"
md5sum -c MD5SUMS >/dev/null 2>&1 || die "a file is damaged; copy the package again"
for f in files/bin/DISKHEALTH/*.sh files/DISKHEALTH.remove; do bash -n $f || die "$f has an error"; done
umask 022
mkdir -p $A/bin/DISKHEALTH $A/ui/DISKHEALTH
[ -f $A/bin/DISKHEALTH/addons.conf.before ] || cp -p $A/addons.conf $A/bin/DISKHEALTH/addons.conf.before
[ -f $A/bin/DISKHEALTH/services.before ] || cp -p /etc/default/services $A/bin/DISKHEALTH/services.before
cp -f files/bin/DISKHEALTH/*.sh $A/bin/DISKHEALTH/ && cp -rf files/ui/DISKHEALTH/* $A/ui/DISKHEALTH/ && cp -f files/DISKHEALTH.remove $A/ || die "copying failed"
chown -R root:root $A/bin/DISKHEALTH; chmod 755 $A/bin/DISKHEALTH $A/bin/DISKHEALTH/*.sh $A/DISKHEALTH.remove
chown -R admin:admin $A/ui/DISKHEALTH; chmod 755 $A/ui/DISKHEALTH/DISKHEALTH_HANDLER.pl
# The page's sign-in rule goes in before the page is listed
cp -f files/apache/DISKHEALTH.conf $H
if ! /usr/sbin/apache-ssl -t -f /etc/frontview/apache/httpd.conf >/dev/null 2>&1; then
  rm -f $H; rm -rf $A/ui/DISKHEALTH $A/bin/DISKHEALTH $A/DISKHEALTH.remove
  die "FrontView's web server refused the new settings; they have been taken out"
fi
on=1; grep -q "^DISKHEALTH=0" /etc/default/services && on=0
sed -i '/^DISKHEALTH=/d;/^DISKHEALTH_SUPPORT=/d' /etc/default/services
printf 'DISKHEALTH=%s\nDISKHEALTH_SUPPORT=1\n' $on >> /etc/default/services
sed -i '/^DISKHEALTH!!/d' $A/addons.conf
echo "DISKHEALTH!!Disk Health!!1.0.1!!$A/bin/DISKHEALTH/start.sh!!$A/bin/DISKHEALTH/stop.sh!!Other" >> $A/addons.conf
killall -USR1 apache-ssl
echo "INSTALLED. Disk Health is `[ $on = 1 ] && echo on || echo off`."
