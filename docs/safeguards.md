# AHP safeguards · 2026-12-25

Run from the Git checkout with the reviewed commit in rev.

    git show "$rev:bin/check-safeguards" | bash -s -- "$rev"

Use pipefail. The short test lanes each have a 25-second limit. The full rehearsal runs only after they pass and takes multiple steps. The runner exports a temporary tree. It never installs services, sends correspondence, or connects to the application database. The input audit reads the actual evidence dependencies with repair disabled.

- Offline tests cover 13 evidence cases, 13 backup, GIS and importer guard cases, and six targeted mutations. An interrupted restore can leave complete verified files and is retried for the remaining files. The source root and its parent must be ordinary directories. Checks assume no concurrent directory replacement.
- The tracker suite runs 21 synthetic tests and 13 selected mutations.
- The database lane runs the pinned 35 schema checks in a temporary home using standalone PostgreSQL. A second test removes the unknown uncertainty guard in a temporary SQL copy and must fail at the expected assertion.
- The physical lane initializes an empty temporary PG17 cluster, verifies a restored copy and rejects a deliberately modified archive. It does not certify the production backup or test an online restore.
- Backup rotation and failure injection use synthetic directories and mocked external calls. Import tests reject a bad manifest and a changed file and test receipt drift. The separate full rehearsal uses the real pinned source files. There is no power-loss simulation or production readiness claim.

Any failed or timed-out lane prevents the final PASS. Keep screening blocked and submissions disabled. This branch changes source code only. Existing Linux installations require a separate deployment.

## Integration audit · 2026-12-25

The runner discovers the Python suite under `tests` in a temporary home. It requires all 87 test IDs in `docs/test-inventory.txt` exactly once, with zero skips. The 84 repository tests and 3 PostgreSQL import tests have separate time limits. Review changes to the inventory alongside test changes. The 21 tracker tests overlap with discovery. It verifies lock contention in separate processes and runs the evidence and geometry SQL fixtures in a separate PostGIS cluster. These synthetic checks do not establish legal clearance.

If all preliminary checks pass, allow at least 6 GiB free under ~/ahp (private temporary directory beside current, outside the source tree) for the full rehearsal. It uses the existing import-once staging function only, with a temporary home and no live cluster connections. CSV preparation and individual PostgreSQL calls have separate 24-second limits. The entire rehearsal can take more than a minute. It checks counts and hashes across 23 tables and rejects a deliberately damaged scratch backup. Temporary source extracts remain private. The test does not replace the daily backup or deploy new services.
