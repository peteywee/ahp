# One-time import of the reviewed v0.6 release

Updated 2026-12-24 CT. Requires the original owner account, pinned AHP release under ~/ahp/current, private PostgreSQL 17 installation, PostGIS 3, python3-gdal and at least 6 GiB free. Keep Linux awake and plugged in. Close other database clients. Expect a maintenance window during which the dedicated local cluster is unavailable. No remote server, passwords, cloud jobs or data downloads are needed.

Run from a reviewed checkout as the Linux owner. Use only the intended command.

| Command | Effect |
|---|---|
| `/usr/bin/python3 -IB bin/import-once simulate` | Full path with two disposable clusters. Never connects to the host database. |
| `/usr/bin/python3 -IB bin/import-once apply` | One-time load into the existing dedicated AHP cluster. A recognized populated retry verifies only. |
| `/usr/bin/python3 -IB tests/test_import_once.py -v` | Isolated tests for corruption, rollback and occupied-target rejection. |

## Gates

1. Verify reviewed code hashes, release, host identity, original schema receipt, free space and exclusive local locks. The existing hourly job has no permanent import permission or trigger.
2. Rehearse locally with pinned inputs and compare the ledger, original outputs, source ID sets, spatial exceptions and negative controls. Remove temporary staging. Back up and restore the populated rehearsal, compare all tables and verify damaged-copy rejection. Keep the exports in a private temporary directory.
3. Recheck the target. Use a smart shutdown. If storage is absent, restore-test the original foundation and verify migration on the copy before upgrading the empty host. Make another verified empty backup after upgrade. Run the synthetic foundation and storage tests only on restored copies. Any failure here prevents data transfer.
4. Open the offline ahp database in standalone mode. Lock all 23 tables and require only the local revision row. Load the 13 populated business tables within one transaction. Preserve identities, advance both identity sequences transactionally, check geometry, scope, link confidence, review state and the source ledger. Compare sorted table exports with expected SHA-256 values before committing. The local revision retains its own time and digest.
5. Check the committed state independently. Create a private populated backup and restore it to a new scratch directory. Require file and table equality. Restart and check the local socket, database identity, source count, ledger, inventory, storage schema and zero screening results. A final PASS requires every check. A simulated result is labeled SIMULATION_PASS.

## Expected accounting

The full drill expects 220,093 source rows and dispositions, 109,599 projected polygons, 61 geometry exceptions, 98,601 inventory records, 2,516 reviews, 98,603 candidate property links, 349 community links and 427 historical facility points. No screening or approval decisions are created. Input observations are retained separately from the start of the local ingestion batch. Unknown acquisition time stays unknown.

## Recovery and privacy

Private evidence is under ~/.local/state/ahp-backups. Each dated apply directory contains a result and the backups completed during that attempt. Keep the before and after copies, verified.json, files.json, cluster/ and the private first-import.json plan together. A populated backup is a full local cluster copy containing private information. Store a protected off-device copy. Never upload these files to GitHub.

If the transaction fails before commit, outstanding changes roll back. An already applied empty storage upgrade remains. After commit, a failure in backup, restart or verification can leave the load present with status BLOCKED. Never delete the database or force a reload. Rerun the same apply command after resolving the reported problem. With a matching populated target and local plan this makes a fresh backup, restores and compares it without inserting again. A missing plan, unknown state or changed rows requires independent review. This is an initial snapshot check, not a refresh or ongoing backup schedule.

The online probe is intentionally separate from the AMD64 offline simulation. The Linux owner's final result establishes host completion. Each standalone database command has a 24-second budget. The complete sequence can take several minutes. Keep the terminal open until it finishes.
