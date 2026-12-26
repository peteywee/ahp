# Arlington Housing Project

Updated 2026-12-24 CT · Local database and controlled first import

AHP keeps source evidence, parcel geometry, housing inventory and modeled screening separate. Individual eligibility is always NOT_ASSESSED. The sample threshold in the tests is synthetic. No local ordinance has been encoded as an active rule.

## Install on Debian 13

Use a separate checkout from the GIS workspace. Run as the ordinary Linux user with Python 3.13. Only the package manager needs sudo. Inspect its proposed changes. Debian may initialize a separate default system cluster during package installation. AHP never selects that cluster.

```bash
bash bin/dependencies
/usr/bin/python3 -B bin/setup
```

The first setup initializes a private PostgreSQL 17 cluster in a staging directory. It installs PostGIS 3, applies both SQL files and runs 35 assertions with synthetic data. The test transaction rolls back. All 16 application tables must be empty before the directory is promoted to ~/.local/share/ahp/pg17. No existing database is overwritten. A failed startup leaves the tested cluster in place. See ~/.local/share/ahp/postgres.log and retry setup. Require both PASS and ONLINE before considering the host ready. The ONLINE fields are database, data directory, empty TCP listen address, table count, PostGIS version and source-row count. On first setup the last number must be zero.

The server uses peer authentication, the owner-only socket directory and port 55432. This is a single-user development cluster. It does not start automatically on reboot. The owner is a local database administrator. Do not expose it to web clients.

```bash
bin/setup status
bin/setup stop
bin/setup start
bin/setup test
/usr/lib/postgresql/17/bin/psql -X -h "$HOME/.local/share/ahp/socket" -p 55432 -d ahp -c 'SELECT count(*) FROM ahp.source_row'
```

Repeat setup checks the original SQL fingerprints and live server. The test command always uses a new temporary cluster. Receipts are in pg17/ahp-receipt.json and last-test.json under the private directory. Keep these local. No service, scheduled job, database import or GitHub Actions workflow is added.

## Evidence and next steps

- [Reconciliation](docs/reconciliation.json) records all 319 archived files and the six retained versions. The consolidated workspace had 405 verified files and 64 passing offline tests with zero skips.
- [Project scope](docs/project-scope.json) retains the Arlington-only boundary and housing grouping decisions.
- [Database test receipt](docs/lab-test.json) records the standalone Linux run. The Chromebook startup check remains separate.
- [Import requirements](docs/import.md) records counts and unresolved evidence. [Rehearsal](docs/rehearsal.md) uses the existing source files in a disposable database only.

Keep original data, maps, archives, local receipts and personal information outside this public repository.

[Automate the offline rehearsal](docs/automation.md) to validate the local release in the [daily pipeline](docs/pipeline.md).

[Permanent storage and recovery](docs/storage.md) adds a pre-import restore drill and an empty-host upgrade. No existing records are loaded into the host.


## First import

[One-time guarded import](docs/first-import.md) is an explicit maintenance command. It handles either the initial 16-table host or the upgraded empty 23-table host. It includes the pre-import checks. The offline check remains a disposable rehearsal only. After a permanent load, do not run the empty-host upgrade again.

## After import · 2026-12-24

[Enable daily backups and restore checks](docs/backups.md) as a local pipeline worker. [The site plan](docs/frontend-plan.md) records future interface requirements. Screening and site deployment remain pending.
