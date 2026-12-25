# AHP local maintenance · 2026-12-24

Candidate based on 7a104432ae8fc22b71415a272b5ee8ce2cd95f67. Host verification pending.

One persistent 02:00 America/Chicago user timer starts backup with restore test, offline rehearsal, evidence with boundary checks, then documents. Checks move from hourly to daily. Run checks after data changes too. Public downloads move from weekly to daily. Watch the eight-edition retention limit. The three file watchers stay event-driven. Backup service retries continue independently. A failed run remains failed even if a later retry succeeds.

## Before cutover

Use a separate checkout at the base above. Apply the patch with git apply after git apply --check. Run /usr/bin/python3 -IB -m unittest discover -s tests -p "test_pipeline*.py" and review the diff. Commit locally after review. Run bin/check-safeguards against that full commit and review all results before host changes. No GitHub Actions needed.

Record enabled and active timers, cron entries, worker versions, service overrides and the most recent verified backup. Preserve a private copy of the user units and link targets. Resolve custom units or old ahp-auto cron entries before switching. Do not proceed with missing workers, active maintenance or an unverified backup.

## Host migration after review

From the repository use the same full reviewed SHA as the argument to each installer through git show, in order of enable-auto, enable-backup, enable-evidence and enable-documents. Each installer runs its worker immediately. Stop on any error. Existing request and tracking watchers remain installed. Check the evidence hook and document guard. The final step runs all four workers again and switches timers.

    set -eo pipefail
    rev=$(git rev-parse HEAD)
    git show "$rev:bin/enable-pipeline" | bash -s -- "$rev"

Check systemctl --user list-timers 'ahp-*' --all and journalctl --user -u ahp-pipeline.service. Require one active daily timer, four successful stages in the same full run and a current restore receipt. Verify again after the first scheduled run. Keep legacy units disabled for recovery until then. Never delete the worker services, pinned data or backup archives.

## Operations

Read ~/.local/state/ahp-pipeline/runs.jsonl. A START without a terminal entry is incomplete. PASS means systemd returned success for the recorded scope. Check worker receipts for actual data freshness. Retry with ~/.local/bin/ahp-pipeline check or substitute backup, evidence or documents. Documents always refreshes evidence first. Exit 75 indicates another run holds the lock. Inspect logs before retrying. The history is append-only and needs periodic size review.

Disabling ahp-pipeline.timer pauses all scheduled work including backups. The installer attempts to restore previously active timers on cutover failure. Confirm their state manually. For full rollback disable the master timer, wait for active work to finish, restore captured units and links, reload the user manager and re-enable only the recorded schedules. Verify the next backup time.

## Missed-run policy · 2026-12-24

The enabled user timer checks one second after systemd user manager startup and daily at 02:00 Central. Linux must be running. No boot order, wake-up or exact execution time is guaranteed. Persistent calendar scheduling also covers missed triggers. During the March DST skip, a second calendar expression targets 03:00 on the second Sunday. A busy pipeline lock returns 75 and requests a retry in 20 seconds subject to the unit start limit.

At startup, use the most recent Central 02:00 deadline (yesterday before 02:00). Several missed days collapse to one due run. A catch-up that crosses the next deadline checks again. Only a successful full run atomically replaces ~/.local/state/ahp-pipeline/completed.json. A missing or malformed receipt triggers a run. A failed or interrupted attempt leaves the deadline due for the next startup or manual --due invocation. A retry may repeat successful stages. A completed deadline logs SKIP. A manual call with no arguments forces a full run.

On the host verify the enabled timer, startup journal and completion day. Restart Linux after a successful run and confirm SKIP. After a missed deadline confirm a single full run on startup. Inspect the backup restore receipt and service results before retiring old units.
