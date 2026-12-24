# Permanent storage and recovery

Updated 2026-12-24 CT. The [Debian amd64 receipt](storage-drill.json) is for the controlled drill. The device needs its own successful run. This change adds empty storage to the local installation. It has no permanent data importer.

## Host procedure

Use the existing private PostgreSQL 17 installation created by bin/setup. Keep the original v0.6.0 release and archive. Close other database sessions, connect power and leave Linux running. Allow at least 4 GiB of free space in the Linux home filesystem. Run `bash bin/preimport` from the reviewed release as the owner, without sudo.

1. Check the private server identity, application table count and pinned foundation files. Start it if stopped.
2. Run a full rehearsal using the existing files inside a throwaway cluster. Store the evidence, compare CSV fields, drop transient staging, make an offline physical backup and restore to a different directory. Compare every table. Damage one file in the disposable backup and require rejection. Delete all drill data. Only aggregate evidence remains.
3. Stop the dedicated host cluster using smart shutdown for a brief maintenance window. Never force disconnect clients. Require a clean shutdown and empty application tables. Existing app sessions can prevent shutdown. If blocked, close them and retry after the prior server exits.
4. Copy the empty cluster and verify every file and directory. Restore it in isolation, run 35 synthetic checks, apply the migration on the restored clone, run the checks again and test retention constraints. Only then apply the DDL transaction to the empty host. A populated application table blocks the migration. No synthetic or housing rows are inserted into the host.
5. Back up and restore the upgraded cluster and verify both the original schema and new storage. Restart the server if online at entry. A successful rerun recognizes the migration hash and verifies a fresh upgraded backup. Old backups remain in place.

Require PREIMPORT PASS, ONLINE and zero source rows. Failure after the DDL commit can leave the empty migration installed. Correct the error and rerun. No automated restore can replace an existing directory. Do not import on a failed or interrupted run. If Linux interrupted a shutdown, inspect the log and run bin/setup start after checking no shutdown is pending.

## Retention

The original 16 tables and four views stay in ahp. Seven tables live in ahp_store. The revision table records the migration digest. Housing stores all exported columns keyed by property. Source ledger preserves original parcel and community decisions. Review holds unresolved records and requires a dated explanation on resolution. Quarantine stores the original rejected geometry, CRS and reason. Community link retains the original evidence for each pair, including review and outside records. Facility point preserves the original point with its source identity. A point never establishes a premises polygon.

Source snapshots keep acquired and ingested times separately. Unknown retrieval requires a note. The historical facility snapshot has no reliably documented acquisition timestamp. The disposable adapter removes the earlier placeholder, uses the rehearsal load start for ingestion and validates the result. A future permanent loader must supply these fields at insertion. Parsed CSV rows are retained as JSON, with empty CSV fields represented as null. Keep the pinned archive for byte-exact files. The existing hourly job remains a separate disposable check. It does not modify the server or run backups.

## Backups and verification

Private artifacts live at `~/.local/state/ahp-backups`. Keep entire before-* and ready-* directories including cluster/, files.json and verified.json. A folder without verified.json is incomplete. The drill receipt records aggregate results only. Directories contain private cluster data and are neither encrypted nor off-device. Copy verified folders to separate protected storage for disk-loss recovery. Never publish them.

To verify an empty host backup again, run `bin/storage verify "$HOME/.local/state/ahp-backups/ready-EXACT-NAME"` using the actual folder name. This restores and tests a scratch copy and removes it. For the populated rehearsal alone run `bin/storage drill "$HOME/ahp/current"`. Rehearsal and offline comparisons use standalone PostgreSQL processes with a 24-second per-command limit. A slower machine can time out. Timed out work never qualifies as a pass.

Physical backups are for the same architecture, PostgreSQL major, compatible extension binaries and managed cluster layout. No external tablespaces or symlinks are supported. Folder hashes protect against accidental damage. Use only trusted backups. These checks cover the pre-import baseline. A production backup schedule, post-import recovery policy and actual cutover are separate decisions.
