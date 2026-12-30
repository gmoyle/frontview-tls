# ReadyNAS NV+ Monitor

This optional service collects aggregate statistics on an NV+ v1. The Home Assistant integration polls one pinned HTTPS endpoint every 60 seconds. No MQTT broker, NAS admin login or FrontView relay is required. The listener has no write operations. It accepts a single source IPv4 address and at most two simultaneous workers.

**Use only on a trusted, isolated LAN.** IP filtering is the only client access control. The certificate pin authenticates the NAS to Home Assistant. Anyone using the allowed source address could read the metrics. Do not expose this service to the internet. Reserve both addresses and check which source IP a container actually uses.

## NAS installation

1. Follow the [Linux build instructions](../README.md#build-on-x86-64-linux). Use build/monitor. The NAS needs Perl, df, cron, start-stop-daemon, an unprivileged admin account that can read the FrontView enclosure log and unused numeric UID and GID 65531. Check that port 8444 and the installation paths below are free.
2. Create /etc/readynas-monitor as root with mode 0711. Copy monitor and snapshot.pl there, owned by root with mode 0555. Review the volume path /c, interface eth0 and inventory path /c/media/Music before installation.
3. Generate a separate ECDSA P-256 certificate on a trusted workstation. For example, with OpenSSL and NAS_IP set to the NAS IPv4 address, run the following in a new private directory outside this checkout.

```sh
umask 077
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
  -keyout key.pem -out cert.pem -days 365 -subj "/CN=ReadyNAS Monitor" \
  -addext "subjectAltName=IP:$NAS_IP"
openssl x509 -in cert.pem -noout -fingerprint -sha256
```

4. Transfer cert.pem and key.pem securely to /etc/readynas-monitor. Set both to owner 65531:65531 and mode 0400. Keep the private key off Home Assistant. Record the fingerprint securely. Plan renewal before expiration and update the pin when the certificate changes.
5. In /etc/readynas-monitor/addresses, put the NAS IPv4 address and Home Assistant source IPv4 address on one line separated by a space, ending with a newline. Use root ownership and mode 0600.
6. Install readynas-monitor.init as /etc/init.d/readynas-monitor, root-owned and mode 0755. Install readynas-monitor.cron as /etc/cron.d/readynas-monitor, root-owned and mode 0644. Remove the inventory line if you do not want music folder scans. The cron jobs must run as the unprivileged admin account. The directory /ramfs/readynas-monitor is created on the first sample.
7. Run /etc/init.d/readynas-monitor start and check the listener on port 8444. From the allowed client, run `python3 verify.py NAS_IP /path/to/cert.pem` with the actual address and public certificate. After verification, on the tested runlevel 3 system, link /etc/rc3.d/S99zzreadynas-monitor to ../init.d/readynas-monitor and test the restart action. No changes to Apache are needed.

## Home Assistant

Copy [custom_components/readynas_nv](../custom_components/readynas_nv/) into the persistent Home Assistant configuration directory as custom_components/readynas_nv. Confirm manifest.json sits immediately inside that directory. Back up any prior version first. Restart Home Assistant, then select **Settings → Devices & services → Add integration → ReadyNAS NV+ Monitor**. Enter the private NAS IPv4 address and SHA-256 certificate fingerprint. A changed certificate requires removing and adding the entry again in this version.

The integration targets recent Home Assistant Core versions supporting ConfigEntry.runtime_data. The [dashboard example](dashboard.yaml) uses built-in cards. Create a new dashboard and match the example entity IDs to the actual device before pasting the YAML. Avoid overwriting an existing dashboard.

## Readings and limits

- 30 sensors cover CPU busy and I/O wait, load, uptime, memory, swap, Ethernet rates, capacity, allocated inodes, volume status, RAID redundancy, fan speed, temperatures and status for four drives, enclosure temperature, sample age and music inventory.
- CPU and Ethernet rates require two samples. Missing or reset counters can leave rates unknown for one interval. Memory excludes buffers and page cache. Allocated inodes include directories and other filesystem objects.
- The health job reads existing logs and filesystem totals each minute. Hardware values older than 15 minutes are suppressed. The inventory job runs at low priority on Sundays at 03:17 NAS time. It counts regular files and logical bytes, including artwork, skipping symlinks and other filesystems. The cache lives in RAM. After reboot, inventory values are unknown until the next run. Run the inventory command from the cron file as admin to seed it sooner.
- The NAS service and calculations were exercised with real SPARC data. Home Assistant setup, dashboards and a full reboot still need validation on the target installation.

## Removal

Remove the integration entry, dashboard and only the readynas_nv component folder. Restart Home Assistant when convenient. On the NAS remove the dedicated cron file and startup link, stop the service with /etc/init.d/readynas-monitor stop, and verify port 8444 is closed. Once any inventory job finishes, remove only this monitor's init script, service files, keys and cached snapshots. The separate FrontView TLS service can keep running.
