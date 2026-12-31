#!/bin/bash
# Installs the SMB2 add-on on a ReadyNAS NV+ v1 (SPARC, RAIDiator 4.1.x). Run as root from this folder.
# It is installed switched OFF: file sharing does not change until it is turned on in FrontView.
A=/etc/frontview/addons
H=/etc/frontview/apache/addons/SMB2.conf
die() { echo "NOT INSTALLED: $*"; exit 1; }
cd "`dirname $0`" || exit 1
[ "`id -u`" = 0 ] || die "run this as root"
case "`uname -m`" in padre|sparc) ;; *) die "this is only for the SPARC ReadyNAS" ;; esac
[ -f $A/addons.conf ] || die "FrontView add-on list not found"
md5sum -c MD5SUMS >/dev/null 2>&1 || die "a file is damaged; copy the package again"
chmod 755 files/bin/SMB2/smbd
files/bin/SMB2/smbd -V | grep -q 3.6.25 || die "the new server does not run on this NAS"
[ `df -k / | awk 'NR==2 { print $4 }'` -gt 51200 ] || die "less than 50 MB free on the system disk"
was=0
if [ -d $A/bin/SMB2 ]; then
  grep -q '^SMB2=1' /etc/default/services && was=1
  sh files/SMB2.remove -upgrade || die "the running version could not be stopped"
fi

umask 022
mkdir -p $A/bin/SMB2/lib $A/bin/SMB2/private $A/bin/SMB2/var/locks $A/ui/SMB2
[ -f $A/bin/SMB2/var/addons.conf.before ] || cp -p $A/addons.conf $A/bin/SMB2/var/addons.conf.before
[ -f $A/bin/SMB2/var/services.before ] || cp -p /etc/default/services $A/bin/SMB2/var/services.before
cp -f files/bin/SMB2/*.sh files/bin/SMB2/smbd files/bin/SMB2/testparm $A/bin/SMB2/ && cp -f files/bin/SMB2/lib/* $A/bin/SMB2/lib/ \
  && cp -rf files/ui/SMB2/* $A/ui/SMB2/ && cp -f files/SMB2.remove $A/ || die "copying failed"
# Version 1.0 kept the Sonos login in the same file as its own admin password
if [ ! -f $A/bin/SMB2/private/sonos ] && grep -q '^nobody:' $A/bin/SMB2/private/smbpasswd 2>/dev/null; then
  (umask 077; grep '^nobody:' $A/bin/SMB2/private/smbpasswd > $A/bin/SMB2/private/sonos)
fi
rm -f $A/bin/SMB2/private/.lock
chown -R root:root $A/bin/SMB2
chmod 755 $A/bin/SMB2 $A/bin/SMB2/*.sh $A/bin/SMB2/smbd $A/bin/SMB2/testparm $A/SMB2.remove
chown -R admin:admin $A/bin/SMB2/private $A/ui/SMB2
chmod 700 $A/bin/SMB2/private
chmod 755 $A/ui/SMB2/SMB2_HANDLER.pl

# The page's sign-in rule goes in before the page is listed
cp -f files/apache/SMB2.conf $H
if ! /usr/sbin/apache-ssl -t -f /etc/frontview/apache/httpd.conf >/dev/null 2>&1; then
  rm -f $H; rm -rf $A/ui/SMB2 $A/bin/SMB2 $A/SMB2.remove
  sed -i '/^SMB2=/d;/^SMB2_SUPPORT=/d' /etc/default/services; sed -i '/^SMB2!!/d' $A/addons.conf
  die "FrontView's web server refused the new settings; they have been taken out"
fi
sed -i '/^SMB2=/d;/^SMB2_SUPPORT=/d' /etc/default/services
printf 'SMB2=%s\nSMB2_SUPPORT=1\n' $was >> /etc/default/services
sed -i '/^SMB2!!/d' $A/addons.conf
echo "SMB2!!SMB2 file sharing!!1.2.0!!$A/bin/SMB2/start.sh!!$A/bin/SMB2/stop.sh!!Other" >> $A/addons.conf
killall -USR1 apache-ssl
[ $was = 1 ] && { $A/bin/SMB2/start.sh || die "updated, but it did not start; the original file sharing is running"; }
echo "INSTALLED. SMB2 is `[ $was = 1 ] && echo on || echo off`."
