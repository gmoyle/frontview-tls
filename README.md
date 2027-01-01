# FrontView TLS · Community Edition for ReadyNAS NV+ v1

## Easy install: one file, nothing to build

**[Download the experimental preview](https://github.com/gmoyle/frontview-tls/releases/tag/v1.0.2-preview)**, then follow the [install guide](addons/ReadyNAS-Community-Package/INSTALL.md). You upload one `.bin` file in FrontView. It adds modern HTTPS, SMB2 (switched off until you want it), Disk Health, the ReadyNAS icon in Windows, a light status page and a faster FrontView. It is an add-on, not a firmware image, and nothing is flashed.

For the SPARC ReadyNAS NV+ v1 on RAIDiator 4.1.16. Tested on one NAS so far.

The rest of this page describes building and installing the original relay by hand. The packaged version differs: it needs no addresses, answers any device on the NAS's own network, and makes its own certificate.

## About the relay

Experimental HTTPS relay for the original SPARC ReadyNAS NV+ v1 running RAIDiator 4.1.16. It runs on the NAS. FrontView still handles authentication, permissions and the application UI.

A browser connects to TCP 8443 with TLS 1.2 or 1.3. The relay forwards the connection to an Apache virtual host on 127.0.0.1:18080. The stock listeners remain in place. One configured client IPv4 address is allowed. Up to 12 child processes handle concurrent connections. Each worker exits after a maximum of five minutes, so avoid long uploads or firmware updates through this experimental endpoint.

## Optional components

| Component | Purpose | Setup |
|---|---|---|
| Community Edition | Adds a header link and browser tab title on HTTPS port 8443. Keeps the original attribution. | [Apply or remove the header](community/) |
| NAS monitor | Serves read-only system and music folder statistics on port 8444 for one Home Assistant client. | [Build and install the monitor](monitor/) |
| Home Assistant | Groups 30 sensors on one device using one HTTPS request per minute. Includes an example dashboard. | [Install the integration](monitor/#home-assistant) · [Plugin source](custom_components/readynas_nv/) |

These optional components are independent. The monitor does not need the admin relay. The repository includes no NETGEAR UI files, credentials, or device certificates.

## Scope and limitations

- Tested on an Infrant IT3107 with a 2.6.17.14 ReadyNAS kernel and 16 KiB pages. Other models, including the NV+ v2, are untested.
- Verified TLS 1.2 and 1.3 with the FrontView authentication challenge. A user confirmed browser login on the preview build. The startup hook was exercised manually. A full power cycle is still unverified.
- Use only on an isolated trusted LAN. Never expose this device to the internet. This leaves legacy services, Apache and the NAS kernel unchanged. All Apache routes available to the loopback host may be reachable through the relay. IP filtering does not replace authentication.
- This old kernel lacks getrandom. The build selects the Mbed TLS /dev/urandom fallback. Make sure the device has a properly seeded random pool before starting. Keep a current backup and independent SSH access.
- The service uses a fixed IPv4 address on each side. Reserve those addresses in DHCP. Certificate renewal is manual. The sample includes no credentials, firmware or prebuilt binaries.

## Build on x86-64 Linux

Use [Bootlin SPARC V8 uClibc](https://toolchains.bootlin.com/downloads/releases/toolchains/sparcv8/tarballs/) stable 2026.08-1. Verify the archive against the upstream SHA-256, extract it and put its bin directory on PATH. Run `sh build.sh` with curl, tar, bzip2, file and sha256sum installed. The script downloads and verifies [Mbed TLS 3.6.8](https://github.com/Mbed-TLS/mbedtls/releases/tag/mbedtls-3.6.8) and produces `build/frontview-tls` and `build/monitor`. The tested build used equivalent commands inside a temporary Debian VM. Review upstream licensing before redistributing linked binaries.

## Manual installation

These notes describe a root-administered machine. Check all paths and numeric IDs first. Stop if they conflict with existing files, users, groups or listeners. Save a copy of the Apache configuration. Keep a separate SSH session open.

1. Verify UID and GID 65532 are unused and the NAS supports numeric IDs with start-stop-daemon. Create /etc/frontview-tls as root with mode 0711. Place the binary there as frontview-tls, owned by root with mode 0555.
2. Create an ECDSA P-256 certificate with an IP subject alternative name matching the NAS. Use a trusted workstation and encrypted transfer. Place cert.pem and unencrypted key.pem in that directory, owned by 65532:65532 with mode 0400. Never commit them. Verify the certificate fingerprint independently before logging in.
3. Write one newline-terminated line in /etc/frontview-tls/addresses containing the NAS IPv4 address, a space and the allowed workstation IPv4 address. Set root ownership and mode 0600.
4. Replace NAS_IPV4 in frontview.conf.in with the NAS address. Install the result as /etc/frontview/apache/addons/FrontViewTLS.conf. Validate with `/usr/sbin/apache-ssl -f /etc/frontview/apache/httpd.conf -t`. Remove the new file if validation fails. Verify the running Apache parent against /var/log/frontview/apache-ssl.pid before sending it USR1 for a graceful reload.
5. Verify that port 18080 listens only on 127.0.0.1. Install frontview-tls.init as /etc/init.d/frontview-tls with root ownership and mode 0755. Run it with the start argument. Check https://NAS_IPV4:8443/admin/ with a client that trusts the exact certificate. Expect HTTP 401 with the Control Panel realm before login. Check that ports 80 and 443 still work.
6. On systems using runlevel 3 with S99rc3, link /etc/rc3.d/S99zzfrontview-tls to ../init.d/frontview-tls. Test restart using that path. Keep the certificate expiration date on your maintenance calendar.

## Rollback

Run /etc/init.d/frontview-tls with the stop argument. Remove only the added startup link and FrontViewTLS.conf. Validate Apache and gracefully reload the verified parent as above. Confirm ports 8443 and 18080 are closed and the original services remain available. Remove the new init script and securely retire the dedicated key and service files. No firmware flash or volume changes are involved.

## Related projects

[readynas-sparc](https://github.com/Zalaano666/readynas-sparc) documents other software for this CPU. [ReadyNasNextGen](https://github.com/beudbeud/ReadyNasNextGen) explores a different operating system for the Duo v1.
