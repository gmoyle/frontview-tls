#!/bin/bash
# Run on the NAS from the unpacked folder. Uses a stand-in for smartctl; no disk test is started.
cd `dirname $0`/..; export DH_T=/ramfs/dhtest; mkdir $DH_T || exit 1; trap 'rm -rf $DH_T' EXIT
cp test/fixtures/* test/fake-smartctl $DH_T; mkdir $DH_T/logs; chmod 755 $DH_T/fake-smartctl; echo DISKHEALTH=1 > $DH_T/services; H=`pwd`/files/ui/DISKHEALTH/DISKHEALTH_HANDLER.pl
cd $DH_T; cp real-hdg idle; for f in 2026_07_25:3 2026_08_02:65469 2026_12_28:65469; do sed "s/65469/${f#*:}/" real-hde > logs/disk_smart_${f%:*}.log; done
reset() { for d in hdc hde hdg hdi; do cp real-$d $d; done; rm -f refuse; : > calls; chown -R admin $DH_T; }
page() { echo -n "$1" | env "DISKHEALTH_SMARTCTL=${REAL:-$DH_T/fake-smartctl}" DISKHEALTH_SERVICES=$DH_T/services DISKHEALTH_LOGS=$DH_T/logs REMOTE_USER=${U-admin} REQUEST_METHOD=${M-POST} HTTP_X_DISKHEALTH=${X-1} CONTENT_TYPE=application/x-www-form-urlencoded CONTENT_LENGTH=${#1} perl -MPOSIX -e 'setgid(98);setuid(98);exec @ARGV' perl $H 2>&1; }
bad=0; ok() { case "$2" in *"$3"*) echo "PASS $1" ;; *) echo "FAIL $1: $2" | cut -c1-600; bad=1 ;; esac; }
no() { case "$2" in *"$3"*) echo "FAIL $1"; bad=1 ;; *) echo "PASS $1" ;; esac; }
reset; r=`page command=Status`; ok "status answers" "$r" "<status>success"; ok "disk 2 reading" "$r" "<pending>65469</pending>"; ok "disk 2 unchanged since" "$r" "<since>2026-08-02</since>"; ok "disk 2 watch" "$r" "<verdict>watch</verdict>"; ok "good disks" "$r" "<verdict>good</verdict>"
[ "$1" = show ] && echo "$r" > /tmp/dh.xml
r=`U= page command=Status`; ok "not signed in refused" "$r" "Sign in"; r=`X= page command=Status`; ok "other site refused" "$r" "did not come"; r=`M=GET page command=Status`; ok "GET refused" "$r" "did not come"
r=`page 'command=Test&disk=2%0Areboot&type=full'`; ok "line break refused" "$r" "Unknown"; : > calls; r=`page 'command=Test&disk=2%3Breboot&type=full'`; ok "odd disk refused" "$r" "Unknown"; r=`page 'command=Test&disk=5&type=full'`; ok "disk 5 refused" "$r" "Unknown"; r=`page 'command=Test&disk=2&type=captive'`; ok "odd test refused" "$r" "Unknown"; no "none of those reached a disk" "`cat calls`" "-t"
r=`page 'command=Test&disk=2&type=full'`; ok "full test starts" "$r" "success"; ok "right command" "`grep -e -t calls`" "-t long /dev/hde"
r=`page command=Status`; ok "shows running, 90% left" "$r" "<left>90</left>"; r=`page 'command=Test&disk=3&type=quick'`; ok "second test refused" "$r" "Disk 2 is already"
r=`page 'command=Stop&disk=2'`; ok "stop works" "$r" "success"; r=`page 'command=Test&disk=3&type=quick'`; ok "quick test starts" "$r" "success"; ok "right command" "`grep -e -t calls | tail -1`" "-t short /dev/hdg"
touch refuse; r=`page 'command=Stop&disk=3'`; ok "says when it did not stop" "$r" "did not stop"; reset; touch refuse; r=`page 'command=Test&disk=1&type=quick'`; ok "says when it did not start" "$r" "did not start"
reset; echo DISKHEALTH=0 > services; r=`page 'command=Test&disk=1&type=quick'`; ok "refused while off" "$r" "Turn Disk Health on"; echo DISKHEALTH=1 > services
reset; cp failed-hde hde; cp passed-hdg hdg; cp unhealthy-hdi hdi; cp asleep hdc; r=`page command=Status`; ok "failed test is bad" "$r" "<verdict>bad</verdict>"; ok "failure sector" "$r" "<sector>123456789</sector>"; ok "hours wrap handled" "$r" "<ago>27</ago>"; ok "asleep" "$r" "<verdict>asleep</verdict>"; ok "passed test" "$r" "<result>Completed without error</result>"
[ "$1" = show ] && echo "$r" > /tmp/dh2.xml
cp missing hdi; r=`page command=Status`; ok "missing disk" "$r" "<verdict>missing</verdict>"; a=`echo "$r" | sed 's/.*<number>4//'`; no "missing disk not called bad" "$a" "bad"
v() { reset; cp $1 hde; page command=Status | sed 's/.*<number>2//;s/<number>3.*//;s/.*<verdict>\([a-z]*\).*/verdict-\1/' | tail -1; }
ok "passed full test clears an old count" "`v full-passed-hde`" verdict-passed; ok "still clear after a later quick or stopped test" "`v full-then-short-hde`" verdict-passed
ok "old full test does not" "`v full-old-hde`" verdict-watch; ok "replaced sectors still watched" "`v full-replaced-hde`" verdict-watch; ok "failed full test not hidden by a quick pass" "`v full-failed-hde`" verdict-bad
mkdir away; mv logs/* away; ok "count with no history still watched" "`v full-passed-hde`" verdict-watch; mv away/* logs; sed -i 's/65469/12/' logs/*; ok "changed count still watched" "`v full-passed-hde`" verdict-watch
t=`date +%s`; r=`REAL="sudo /usr/sbin/smartctl" page command=Status`; ok "real disks answer as FrontView's admin" "$r" "<model>WDC"; echo "real status took about $((`date +%s`-t)) s"; echo "$r" | tr '>' '\n' | grep -c '/verdict'
[ $bad = 0 ] && echo ALL PASS || echo SOME FAILED
