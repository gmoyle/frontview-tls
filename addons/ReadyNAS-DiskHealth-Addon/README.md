# Disk Health add-on for FrontView

Shows what each disk reports about itself and starts or stops the disks' own Quick (about 2 minutes) and Full (several hours) tests. Version 1.0.1, built 31 December 2026. Part of the Community Edition package.

- The tests only read. One disk is tested at a time. A test carries on if the page is closed.
- "Worth watching" means waiting, replaced or unreadable sectors, or logged errors. "Failing" means the disk says so or its last test failed.
- If a Full test passes and the waiting number was already the same before it, the disk shows "Passed its Full test" for 90 running days.
- FrontView's own nightly check ignores waiting sectors; this page shows them, and since when the number has been the same.
- Nothing runs in the background and there are no alerts. FrontView's admin account may already run `smartctl` through sudo, so no permission is added.
- Install: unpack `DiskHealth-addon-1.0.1.tar` on the NAS and run `install.sh` as root. It is on after installing, which starts no test. Remove it from its page.
- Tested: `test/nas-test.sh` on the NAS with a stand-in for `smartctl` (38 checks), a real read-only status, and the page in a browser with stand-in data. Installed on one NAS and through one restart. A real Quick and Full test have been run from the page.
