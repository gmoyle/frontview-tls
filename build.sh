#!/bin/sh
# Run from this checkout on Linux, with the Bootlin bin directory on PATH.
set -eu
umask 022
root=$(pwd)
version=3.6.8
name=mbedtls-$version
mkdir -p build
cd build
curl -fLSs "https://github.com/Mbed-TLS/mbedtls/releases/download/$name/$name.tar.bz2" -o tls.tar.bz2
echo 'bc54b818e87f49c0b3281dd85d24adaede0e63b4e822e3fbd49c005a38b9595b  tls.tar.bz2' | sha256sum -c -
tar xjf tls.tar.bz2
cd "$name/library"
for src in *.c; do
 sparc-linux-gcc -Os -mcpu=v8 -msoft-float -ffunction-sections -fdata-sections \
   -I../include -I. -c "$src"
done
sparc-linux-ar rcs ../../tls.a ./*.o
for target in frontview-tls monitor; do
 case "$target" in
   frontview-tls) source="$root/frontview-tls.c" ;;
   monitor) source="$root/monitor/monitor.c" ;;
 esac
 sparc-linux-gcc -static -Os -s -mcpu=v8 -msoft-float -I../include \
   "$source" entropy_poll.c '-DMBEDTLS_PLATFORM_DEV_RANDOM="/dev/urandom"' \
   ../../tls.a -Wl,--gc-sections -o "../../$target"
 file "../../$target"
done
