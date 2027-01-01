#!/bin/sh
# Afterwards run: python fix-sdiv.py /relay frontview-tls-lan   (works around a fault in the ReadyNAS chip)
export PATH=/tc/bin:/usr/bin:/usr/sbin:/bin:/sbin
mount -t proc proc /proc; mount -t devtmpfs devtmpfs /dev
exec >/dev/console 2>&1
sparc-linux-gcc -static -Os -s -Wall -mcpu=v8 -msoft-float -I/tls/include /relay.c /tls/library/entropy_poll.c '-DMBEDTLS_PLATFORM_DEV_RANDOM="/dev/urandom"' /usr/lib/tls.a -Wl,--gc-sections -o /relay || echo BUILDFAILED
dmesg -n 1 2>/dev/null
echo SUM $(sha256sum /relay || busybox sha256sum /relay)
echo RESULT
busybox base64 /relay
echo FINISHED
echo o >/proc/sysrq-trigger
sleep 5
