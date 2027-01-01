# ReadyNAS Community Edition 1.0.2: experimental preview

**[Download ReadyNAS-Community-1.0.2.bin](https://github.com/gmoyle/frontview-tls/releases/download/v1.0.2-preview/ReadyNAS-Community-1.0.2.bin)** and upload it in FrontView. There is nothing to build.

One file adds these to an original SPARC ReadyNAS running RAIDiator 4.1.16:

| Part | What it does |
|---|---|
| Modern HTTPS | Opens FrontView in current browsers at `https://YOUR-NAS:8443/admin/`, from your own network only |
| Windows icon | Keeps the ReadyNAS icon in Windows under Network, and opens FrontView from it. Needs UPnP on in FrontView |
| SMB2 | Lets current Windows and phones open your shares. Installed **off**; turn it on under Services > Installed Add-ons |
| Disk Health | Shows each disk's condition and runs its built-in tests |
| Quick Page | A light status page at `/lite/` |
| Faster FrontView | More web workers and fewer repeated requests |

This is an add-on, not a firmware image. It flashes nothing and does not touch your volume. It is unofficial and is not made or supported by NETGEAR.

## Before you start
- For the ReadyNAS NV+ v1. Not for the NV+ v2, or for Intel or ARM models. Tested on one NV+ v1 with 1 GB of memory; other SPARC models and standard memory are untested.
- Update to RAIDiator 4.1.16 first. The installer stops if the version is different.
- Have a current backup.

## Not tested yet
- The Firefox step below.
- Any other ReadyNAS, or one with standard memory.
- The modern HTTPS part through a restart. SMB2, Disk Health and the Quick Page passed one.

If you try it, please [tell us how it went](https://github.com/gmoyle/frontview-tls/issues), including your model and memory size.

## Install
1. Open FrontView. An unmodified ReadyNAS only offers old HTTPS, which Chrome and Edge refuse. In Firefox, open `about:config`, set `security.tls.version.min` to `1`, and go to `https://YOUR-NAS/admin/`. **Set it back afterwards.**
2. Go to **System > Update > Local**, choose `ReadyNAS-Community-1.0.2.bin` and click **Upload and verify image**.
3. Click **Perform System Update**. It takes about 30 seconds and needs no restart.
4. Wait half a minute, then open `https://YOUR-NAS:8443/admin/` in any current browser. After a restart, allow about five minutes. The browser warns about the certificate once, because each NAS makes its own.

## Remove
Use **Remove** on each add-on's page. Removing Community Edition restores FrontView's original files. If something stops the installation, the reason is in `/var/log/frontview/community-install.log`.

## Update from an earlier version
Please update from 1.0.0 and 1.0.1. Their SMB2 and HTTPS programs could be affected by a fault in the ReadyNAS chip, which gets some divisions of negative numbers wrong. We have not seen damaged files. Version 1.0.2 avoids the fault.

Install the new file the same way. Your settings and SMB2 passwords are kept. If SMB2 is on, connected computers drop for a few seconds.

## Limits
- Port 8443 answers only devices on the same network range, so not other VLANs. Never open it to the internet.
- The NAS's old system software still has old security holes. Keep it on a trusted network.

Third-party software and source code: [NOTICE.md](NOTICE.md).
