# AHP local maintenance · 2026-12-24

V2 installation review · 2026-12-25. A live 02:00 run passed on December 25. Recovery after an actual missed start remains unverified.

One persistent 02:00 America/Chicago user timer starts backup with restore test, offline rehearsal, evidence with boundary checks, then documents. Checks move from hourly to daily. Run checks after data changes too. Public downloads move from weekly to daily. Watch the eight-edition retention limit. The three file watchers stay event-driven. Backup service retries continue independently. A failed run remains failed even if a later retry succeeds.

## Before cutover

Use a separate checkout of the exact reviewed V2 revision. Run /usr/bin/python3 -IB -m unittest discover -s tests -p "test_pipeline*.py" and review the diff. Commit locally after review. Run bin/check-safeguards against that full commit and review all results before host changes. No GitHub Actions needed.

Record enabled and active timers, cron entries, worker versions, service overrides and the most recent verified backup. Preserve a private copy of the user units and link targets. Resolve custom units or old ahp-auto cron entries before switching. Do not proceed with missing workers, active maintenance or an unverified backup.

## Host migration after review

From the repository use the same full reviewed SHA as the argument to each installer through git show, in order of enable-auto, enable-backup, enable-evidence and enable-documents. Each installer runs its worker immediately. Stop on any error. Existing request and tracking watchers remain installed. Check the evidence hook and document guard. The final step installs the four commands and service override, checks the current maintenance day and switches timers. Matching files from an earlier attempt may be reused. Conflicts stop installation. Rollback restores previous schedules and leaves installed files and job history in place. Do not run this installer on a healthy active schedule just to check it.

    set -eo pipefail
    rev=$(git rev-parse HEAD)
    git show "$rev:bin/enable-pipeline" | bash -s -- "$rev"

Check systemctl --user list-timers 'ahp-*' --all and journalctl --user -u ahp-pipeline.service. Require one active daily timer, four successful stages in the same full run and a current restore receipt. Verify again after the first scheduled run. Keep legacy units disabled for recovery until then. Never delete the worker services, pinned data or backup archives.

## Operations

Read ~/.local/state/ahp-pipeline/runs.jsonl. A START without a terminal entry is incomplete. PASS means systemd returned success for the recorded scope. Check worker receipts for actual data freshness. Retry with ~/.local/bin/ahp-pipeline check or substitute backup, evidence or documents. Documents always refreshes evidence first. Exit 75 indicates another run holds the lock. Inspect logs before retrying. The scheduled runner rotates the log at 1 MiB before a new run and retains one previous log. Use ~/.local/bin/ahp-status to inspect results and ~/.local/bin/ahp-resume to resume known failed work. Review interrupted workers before retrying.

Disabling ahp-pipeline.timer pauses all scheduled work including backups. The installer attempts to restore previously active timers on cutover failure. Confirm their state manually. For full rollback disable the master timer, wait for active work to finish, restore captured units and links, reload the user manager and re-enable only the recorded schedules. Verify the next backup time.

## Missed-run policy · 2026-12-24

The enabled user timer checks one second after systemd user manager startup and daily at 02:00 Central. Linux must be running. No boot order, wake-up or exact execution time is guaranteed. Persistent calendar scheduling also covers missed triggers. During the March DST skip, a second calendar expression targets 03:00 on the second Sunday. A busy pipeline lock returns 75 and requests a retry in 20 seconds subject to the unit start limit.

At startup, use the most recent Central 02:00 deadline (yesterday before 02:00). Several missed days collapse to one due run. A catch-up that crosses the next deadline checks again. Only a successful full run atomically replaces ~/.local/state/ahp-pipeline/completed.json. The scheduled V2 runner rejects invalid receipts. A missing receipt causes it to inspect the current day’s log. A recorded failure leaves unfinished jobs due for the next invocation. An unresolved worker START on that day requires review. A completed deadline logs SKIP. A manual call with no arguments forces a full run.

On the host verify the enabled timer, startup journal and completion day. Restart Linux after a successful run and confirm SKIP. After a missed deadline confirm a single full run on startup. Inspect the backup restore receipt and service results before retiring old units.
