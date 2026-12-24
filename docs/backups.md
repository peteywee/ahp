# Daily physical backups

Updated 2026-12-24 CT. Use after the verified first import. Run from the AHP Git checkout as the cluster owner with a running systemd user manager.

```bash
set -o pipefail
git fetch origin main &&
rev=$(git rev-parse 'FETCH_HEAD^{commit}') &&
git show "$rev:bin/enable-backup" | bash -s -- "$rev"
```

The installer checks the pinned files, enables the timer and requests an immediate run. Require an active timer, a next trigger and a fresh PASS receipt. Check the timestamp even if an older receipt passed. The timer runs at 04:00 America/Chicago with one catch-up after missed runs when the user manager returns. Linux must be running. Failures retry after 15 minutes with at most three starts per four hours. The hourly rehearsal remains independent.

```bash
systemctl --user list-timers ahp-backup.timer --no-pager
~/.local/bin/ahp-backup status
~/.local/bin/ahp-backup verify
journalctl --user -u ahp-backup.service -n 25 --no-pager
```

The online path streams a local PG17 base backup with WAL, verifies the manifest, replays a private temporary copy over an isolated Unix socket and shuts that copy down. A cleanly stopped cluster uses a checksum inventory before and after copying. Both paths test a separate restore with the expected 23 tables, imported row count floors, four views, revision, source reconciliation and PostGIS distance check. An intentional change below a floor or schema change requires reviewing the baseline. The script never replaces the live cluster.

Keep one verified daily backup. Scheduled and manual runs share the same lock and retention policy. The first successful run after upgrading from v0.7.0 removes older managed daily copies. Each replacement must pass a restore before the previous copy is removed. There is no daily history to roll back to after replacement. Separate first-import backups remain untouched. Allow one retained cluster plus three working copies and 512 MiB of headroom. Keep private files under ~/.local/state/ahp-backups/daily/ out of Git. These local copies cannot protect against device loss. Arrange encrypted off-device storage separately.

If blocked, inspect logs, disk space and cluster status. Database subprocesses have a 24-second limit. Retry with ~/.local/bin/ahp-backup run. Verify checks the newest archive independently. For recovery, preserve the original and the complete archive, restore into a separate compatible PG17/PostGIS environment and verify before any cutover. To pause scheduling use systemctl --user disable --now ahp-backup.timer.
