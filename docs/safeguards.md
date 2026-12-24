# AHP safeguards · 2026-12-24

Run from the Git checkout with the reviewed commit in rev.

    git show "$rev:bin/check-safeguards" | bash -s -- "$rev"

Use pipefail. Each test lane has a 25-second limit. The runner exports a temporary tree. It never installs services, sends correspondence, or connects to the application database. The last check reads the actual evidence dependencies with repair disabled.

- Offline tests cover 13 evidence cases, 13 backup, GIS and importer guard cases, and six targeted mutations. An interrupted restore can leave complete verified files and is retried for the remaining files. The source root and its parent must be ordinary directories. Checks assume no concurrent directory replacement.
- The tracker suite runs 21 synthetic tests and 13 selected mutations.
- The database lane runs the pinned 35 schema checks in a temporary home using standalone PostgreSQL. A second test removes the unknown uncertainty guard in a temporary SQL copy and must fail at the expected assertion.
- The physical lane initializes an empty temporary PG17 cluster, verifies a restored copy and rejects a deliberately modified archive. It does not certify the production backup or test an online restore.
- Backup rotation and failure injection use synthetic directories and mocked external calls. Import tests reject a bad manifest and a changed file and test receipt drift. No full import, power-loss simulation or production readiness claim is implied.

Any failed or timed-out lane prevents the final PASS. Keep screening blocked and submissions disabled. This branch changes source code only. Existing Linux installations require a separate deployment.
