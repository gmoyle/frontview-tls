#!/bin/bash
# Installs the Community Edition part: HTTPS for current browsers, the Windows icon, faster FrontView pages and the badge.
A=/etc/frontview/addons
die() { echo "NOT INSTALLED: $*"; exit 1; }
cd "`dirname $0`" || exit 1
if [ -x $A/bin/COMMUNITY/tune.sh ]; then $A/bin/COMMUNITY/stop.sh; $A/bin/COMMUNITY/tune.sh undo; [ -x $A/bin/COMMUNITY/icon.sh ] && $A/bin/COMMUNITY/icon.sh undo; fi
umask 022
mkdir -p $A/bin/COMMUNITY $A/ui/COMMUNITY
cp -f files/bin/COMMUNITY/* $A/bin/COMMUNITY/ && cp -rf files/ui/COMMUNITY/* $A/ui/COMMUNITY/ && cp -f files/COMMUNITY.remove $A/ && cp -f files/apache/COMMUNITY.conf /etc/frontview/apache/addons/ || die "copying failed"
chown -R root:root $A/bin/COMMUNITY; chmod 755 $A/bin/COMMUNITY $A/bin/COMMUNITY/*.sh $A/bin/COMMUNITY/frontview-tls-lan $A/COMMUNITY.remove
chown -R admin:admin $A/ui/COMMUNITY; chmod 755 $A/ui/COMMUNITY/COMMUNITY_HANDLER.pl
sed -i '/^COMMUNITY=/d;/^COMMUNITY_SUPPORT=/d' /etc/default/services
printf 'COMMUNITY=1\nCOMMUNITY_SUPPORT=1\n' >> /etc/default/services
sed -i '/^COMMUNITY!!/d' $A/addons.conf
echo "COMMUNITY!!Community Edition!!1.0.1!!$A/bin/COMMUNITY/start.sh!!$A/bin/COMMUNITY/stop.sh!!Other" >> $A/addons.conf
$A/bin/COMMUNITY/tune.sh apply
if ! $A/bin/COMMUNITY/start.sh; then $A/COMMUNITY.remove; die "port 8443 did not open; everything in this part has been taken out"; fi
$A/bin/COMMUNITY/icon.sh apply
echo "INSTALLED. Open https://this-nas:8443/admin/"
