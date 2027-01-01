# Third-party software in this package

| Software | Licence | Source |
|---|---|---|
| Samba 3.6.25, modified | GPL v3 ([text](COPYING-GPL3.txt)) | In `ReadyNAS-Community-1.0.2-source.zip`, with every change and build script |
| Mbed TLS 3.6.8 | Apache 2.0 or GPL v2+ ([text](LICENSE-MbedTLS.txt)) | [Mbed TLS releases](https://github.com/Mbed-TLS/mbedtls/releases/tag/mbedtls-3.6.8) |
| uClibc-ng, linked in from the Bootlin SPARC toolchain 2026.08-1 | LGPL v2.1 | [Bootlin toolchains](https://toolchains.bootlin.com/) |

Our changes to Samba are under the GPL v3 too. Main changes: calls the old 2.6.17 kernel lacks are replaced, and CVE-2017-7494 is fixed. After building, `src/fix-sdiv.py` replaces every signed division in the programs, the C library's included, because the ReadyNAS chip gets some of them wrong.

The package contains no NETGEAR code. Its installer edits FrontView's own files on your NAS and keeps the originals. ReadyNAS, RAIDiator and FrontView belong to NETGEAR.
