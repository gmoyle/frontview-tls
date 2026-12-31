#!/bin/bash
# Run by FrontView when the package is installed. Nothing is changed until every check has passed.
LOG=/var/log/frontview/community-install.log
here=`pwd`
exec 3>&1 >>$LOG 2>&1
echo "== `date`"
die() { echo "STOPPED: $*"; echo "STOPPED: $*" >&3; exit 1; }
[ "`id -u`" = 0 ] || die "this must be installed by FrontView"
case "`uname -m`" in padre|sparc) ;; *) die "this is only for the SPARC ReadyNAS" ;; esac
grep -q 'version=4.01c1-p16' /etc/raidiator_version || die "update the ReadyNAS to RAIDiator 4.1.16 first"
[ `df -k / | awk 'NR==2 { print $4 }'` -gt 61440 ] || die "less than 60 MB free on the system disk"
md5sum -c MD5SUMS >/dev/null 2>&1 || die "the package is damaged; download it again"
/usr/sbin/apache-ssl -t -f /etc/frontview/apache/httpd.conf || die "FrontView's web server settings already have an error"
own=0; [ -x /etc/frontview-tls/frontview-tls ] && own=1
[ $own = 1 ] || [ -d /etc/frontview/addons/bin/COMMUNITY ] || ! netstat -ltn | grep -q ':8443 ' || die "something else is already using port 8443"
part() { echo "-- $1"; ( cd $here/$1 && bash install.sh 3>&- ) || die "the $2 part was not installed; see $LOG"; }
part lite "Quick Page"
part diskhealth "Disk Health"
part smb2 "SMB2"
# A NAS set up by hand with the earlier HTTPS relay keeps that one
[ $own = 1 ] && echo "The existing HTTPS relay was kept" || part community "Community Edition"
echo "FINISHED"
cd /; rm -rf "$here"
exit 0
