# Shared settings and helpers for the SMB2 add-on. SMB2_* variables exist for testing only.
P=${SMB2_BASE:-/etc/frontview/addons/bin/SMB2}
NEW=$P/smbd
CONF=$P/lib/smb.conf
PASSDB=$P/private/smbpasswd
SONOS=$P/private/sonos
FAST=$P/private/fast
STOCKPASS=${SMB2_STOCKPASS:-/etc/samba/smbpasswd}
STOCKCONF=${SMB2_STOCKCONF:-/etc/samba/smb.conf}
UNIXUSERS=${SMB2_UNIXUSERS:-/etc/passwd}
WATCHPID=$P/var/watch.pid
PORTS=${SMB2_PORTS:-445 139}
HOSTS=${SMB2_HOSTS:-192.168. 10. 172.16.0.0/255.240.0.0 127.}
SHARES=${SMB2_SHARES:-/etc/frontview/samba/Shares.conf}
SERVICES=${SMB2_SERVICES:-/etc/default/services}
STOCK=${SMB2_STOCK:-/usr/sbin/smbd}
STOCKARGS=${SMB2_STOCKARGS:--D}
MUSIC=${SMB2_MUSIC:-/c/media/Music}
PATH=/sbin:/bin:/usr/sbin:/usr/bin
export PATH
unset TMPDIR

say() {
  _s=`stat -c %s $P/var/addon.log 2>/dev/null`
  [ "${_s:-0}" -gt 65536 ] && mv -f $P/var/addon.log $P/var/addon.log.old
  echo "`date '+%F %T'` $*" >> $P/var/addon.log
}

# Process IDs whose program file is exactly $1, so the two smbd programs are never confused
pids_of() {
  for _p in `pidof smbd`; do
    [ "`readlink /proc/$_p/exe 2>/dev/null`" = "$1" ] && echo $_p
  done
}

stop_prog() {
  _l=`pids_of $1`
  [ -z "$_l" ] && return 0
  kill $_l 2>/dev/null
  for _i in 1 2 3 4 5 6; do
    sleep 1
    [ -z "`pids_of $1`" ] && return 0
  done
  _l=`pids_of $1`
  [ -n "$_l" ] && kill -9 $_l 2>/dev/null
  sleep 1
  [ -z "`pids_of $1`" ]
}

# True when the new server itself is listening on every wanted port
listening() {
  _n=" `echo $(pids_of $NEW)` "
  for _port in $PORTS; do
    _o=`netstat -lntp 2>/dev/null | awk -v p=":$_port" 'substr($4,length($4)-length(p)+1)==p { split($7,a,"/"); print a[1]; exit }'`
    [ -z "$_o" ] && return 1
    case "$_n" in *" $_o "*) ;; *) return 1 ;; esac
  done
  return 0
}

stock_wanted() { grep -q '^SAMBA=1' $SERVICES; }

start_stock() {
  stock_wanted || return 0
  [ -n "`pids_of $STOCK`" ] && return 0
  $STOCK $STOCKARGS </dev/null >/dev/null 2>&1
}

watcher_pid() {
  _w=`cat $WATCHPID 2>/dev/null`
  [ -n "$_w" ] && grep -q "$P/watch.sh" /proc/$_w/cmdline 2>/dev/null && echo $_w
}
