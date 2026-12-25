# AHP private maintenance · 2026-12-24

Run from ~/ahp/repo with pipefail and the reviewed commit in rev.

    git show "$rev:bin/enable-maintenance" | bash -s -- "$rev"

The installer verifies the archived scripts, runs the pinned synthetic suite and performs a real tracker backup and scratch restore before enabling timers. A conflict with a different unit stops installation. The existing hourly checks, PostgreSQL daily backup, evidence collection and tracker versions stay in place. No outbound mail, submissions, paid services or database deployments are enabled.

- 04:30 daily, America/Chicago. ahp-tracker-backup.service compares ledger, prepared copies, inbox, audit and cost review. It verifies SQLite integrity and cross-checks recorded cases and file hashes. The first snapshot requires a coherent source. Later snapshots must preserve recorded history, prepared files and existing inbox messages. Do not rename or remove inbox items without reviewing retention. A busy lock, unprocessed journal, pending write or corrupted prior snapshot stops rotation. Inspect the journal before remediation. Do not delete a failed backup automatically.
- 05:15 Saturday, America/Chicago. ahp-adversarial.service uses only local Git objects pinned by the installer. The synthetic suite exercises integration, backup, contention, SQL, geometry and mutation checks. It excludes live input verification and full data rehearsal. Keep the repository at ~/ahp/repo and retain the pinned commit. Missed timers can catch up after login. Each lane is bounded separately. The weekly suite may take several minutes in total.

## Restore drill

    tracker="$HOME/.local/share/ahp-maintenance/current/bin/tracker-backup"
    /usr/bin/python3 -IB "$tracker" verify
    /usr/bin/python3 -IB "$tracker" restore-copy

The second command deliberately creates a separate private directory for inspection. It never switches or overwrites the active tracker. Review copies are operator-created and retained. Scheduled snapshots atomically replace only ~/.local/state/ahp-tracker-backup/current.zip after scratch verification. Temporary working files can remain after an abrupt kill. The ZIP is private and unencrypted on the same disk. It cannot protect against disk loss or malicious changes by the account owner. It covers files under tracking only. It excludes the original request archive, external email accounts and the PostgreSQL cluster.

## Status and rollback

    systemctl --user list-timers ahp-tracker-backup.timer ahp-adversarial.timer --no-pager
    journalctl --user -u ahp-tracker-backup.service -u ahp-adversarial.service -n 30 --no-pager
    systemctl --user disable --now ahp-tracker-backup.timer ahp-adversarial.timer

The last command stops future scheduled runs. It leaves the backup and working register intact. To pin a different reviewed revision, rerun the installer with its full SHA.
