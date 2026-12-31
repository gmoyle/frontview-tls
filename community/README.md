# Community Edition header

[header.html](header.html) adds a small badge to the left of the ReadyNAS model name and changes the page title on HTTPS port 8443. The badge links to this repository. It makes no external requests until clicked. The script leaves standard HTTP and HTTPS pages alone.

## Install on RAIDiator 4.1.16

1. Copy only header.html to a private staging location on the NAS. Keep a working SSH session open.
2. Back up /frontview/ui/resource/html/index.html outside the web root. Keep its original owner, group and mode. Confirm the page has exactly one closing body tag, an element with the id model and no existing fv-community badge.
3. Insert the full contents of header.html immediately before the closing body tag in a working copy. Preserve the original encoding, scripts and copyright comments. Do not publish the resulting file.
4. Check that removing the insertion reproduces the original bytes. Replace the page atomically on the same filesystem with the original ownership and permissions.
5. Hard-refresh /admin/ through port 8443. Check the title, badge and link, and that no tabs cover the badge. No Apache restart is required.

## Rollback

If the underlying firmware is unchanged, restore the backed-up page with its original permissions and hard-refresh. After a firmware update, remove just the marked block instead of restoring an older page. Recheck compatibility before applying the header to another build.

Run `node tests/header.cjs` from the repository root to test the port guard and duplicate prevention against a mock document.
