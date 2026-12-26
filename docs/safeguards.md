# AHP safeguards · 2026-12-26

Run from the Git checkout with the reviewed commit in rev.

    git show "$rev:bin/check-safeguards" | bash -s -- "$rev"

Use pipefail. The short test lanes each have a 25-second limit. The full rehearsal runs only after they pass and takes multiple steps. The runner exports a temporary tree. It never installs services, sends correspondence, or connects to the application database. The input audit reads the actual evidence dependencies with repair disabled.

- Offline tests cover 13 evidence cases, 13 backup, GIS and importer guard cases, and six targeted mutations. An interrupted restore can leave complete verified files and is retried for the remaining files. The source root and its parent must be ordinary directories. Checks assume no concurrent directory replacement.
- The tracker suite runs 21 synthetic tests and 13 selected mutations.
- The database lane runs the pinned 35 schema checks in a temporary home using standalone PostgreSQL. A second test removes the unknown uncertainty guard in a temporary SQL copy and must fail at the expected assertion.
- The physical lane initializes an empty temporary PG17 cluster, verifies a restored copy and rejects a deliberately modified archive. It does not certify the production backup or test an online restore.
- Backup rotation and failure injection use synthetic directories and mocked external calls. Import tests reject a bad manifest and a changed file and test receipt drift. The separate full rehearsal uses the real pinned source files. There is no power-loss simulation or production readiness claim.

Any failed or timed-out lane prevents the final PASS. Keep screening blocked and submissions disabled. This branch changes source code only. Existing Linux installations require a separate deployment.

## Integration audit · 2026-12-26

The runner discovers the Python suite under `tests` in a temporary home. It requires all 92 test IDs in `docs/test-inventory.txt` exactly once, with zero skips. The 89 repository tests and 3 PostgreSQL import tests have separate time limits. Review changes to the inventory alongside test changes. The 21 tracker tests overlap with discovery. It verifies lock contention in separate processes and runs the evidence and geometry SQL fixtures in a separate PostGIS cluster. These synthetic checks do not establish legal clearance.

If all preliminary checks pass, allow at least 6 GiB free under ~/ahp (private temporary directory beside current, outside the source tree) for the full rehearsal. It uses the existing import-once staging function only, with a temporary home and no live cluster connections. CSV preparation and individual PostgreSQL calls have separate 24-second limits. The entire rehearsal can take more than a minute. It checks counts and hashes across 23 tables and rejects a deliberately damaged scratch backup. Temporary source extracts remain private. The test does not replace the daily backup or deploy new services.

## Recovery and off-device copy plan · 2026-12-26

The monitor requires an offset-aware backup verification timestamp within the current America/Chicago maintenance day (02:00 boundary) and no later than the check. This tests freshness. Use the backup verifier for an actual restore.

The scheduled runner and resume command check stage order. They sync final success to the log before replacing the receipt. If receipt publication fails after success, rerun the same command within that maintenance day to rebuild the receipt without repeating workers. If the log is truncated, has an unknown worker outcome or disagrees with an existing receipt, preserve both files privately and compare against the service journal and worker receipts. Never fabricate a PASS or remove an unknown outcome to force a retry.

The following is a plan only. No external backup is configured by this change.

1. Choose an owner-controlled encrypted external disk and store recovery credentials separately. Keep it disconnected between updates. Never use the public Git repository for evidence.
2. After a successful restore check, copy the entire verified daily folder, its matching latest.json, the pinned source release ZIP and the exact Git revision to private staging on the disk. Keep the prior verified copy until replacement passes. Check the ID and hashes before and after copying. Stop if rotation occurred.
3. Separately protect evidence snapshots, requests, replies and the tracker. Take a consistent SQLite backup while writes are paused. Include the database, prepared files and ledger history together. Do not assume PostgreSQL contains these files.
4. On an isolated compatible Linux host with PostgreSQL 17 and PostGIS, verify copied manifests, restore into scratch, compare the 23 tables and source dispositions, and reconcile tracker IDs and file hashes without sending anything. Record the snapshot ID, date and result. Promote only a verified replacement and retain one verified off-device generation. Never overwrite the live cluster during a drill.
