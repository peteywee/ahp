# Arlington import rehearsal

Verified 2026-12-23 CT on Debian amd64 using the saved v0.6.0 release and the foundation schema. [Machine receipt](rehearsal.json). The prior ARM64 result covers the schema and 35 synthetic tests only.

## Reproduce offline

Use the setup dependencies plus Debian python3-gdal. Run as your regular user from this checkout, with the path to the extracted v0.6.0 release or the consolidated current workspace. Allow several GB of free local temporary disk. Progress goes to stderr and a successful run emits one JSON receipt on stdout.

```bash
/usr/bin/python3 -B bin/rehearse "$HOME/ahp/current"
```

The runner never uses psql, TCP, a live socket or an existing PGDATA directory. It starts standalone PostgreSQL processes against a new private temporary cluster. Each SQL phase runs in a transaction and each backend invocation has a 24-second timeout. Slower machines may time out. Treat any failure as an incomplete rehearsal. Successful exit requires cleanup. A forced machine shutdown may leave private temporary files. Do not commit any input data, staging files or logs.

The SQL phase file requires this runner. Never execute it directly on a persistent database. The source manifest is pinned and the input files, release ID lists, original CSV digests and schema checksums are verified. The runner does not download or repair data.

## Reconciliation

- 109,660 parcel and 109,660 land-use IDs pair by unique TaxParcelId. Land-use dispositions follow the paired parcel. All raw features, including unprojectable records, enter the source ledger.
- 109,599 parcel geometries passed the original boundary classifications and spatial checks. Four short rings failed decoding. Another 57 invalid shapes are quarantined. All 61 correspond to the original geometry flags. Of these, 59 belong to the 2,516 housing review rows and two were excluded by land use. No geometry edits.
- The 346 community records resolve to 252 inventory candidates, 93 reviews and one outside the project. All 349 community link endpoints match the original source. The outside link uses the source GlobalID because it intentionally has no output property.
- The 98,601 properties consist of 98,349 source-designated single-family rows and 252 complexes. The existing HOUSE code is a broad source category. Physical subtypes remain unknown. All 98,603 parcel links are candidates. No complete footprints are asserted.
- 427 historical facility points use snapshot-local ordinal identifiers. The archive has no trustworthy single collection timestamp. The trial records ingestion time explicitly labeled in the snapshot authority. No premises, coverage or screening decisions are inferred.
- All 220,093 source rows have exactly one disposition. The housing files are derived outputs and must not be added to that denominator.

## Failure checks and limits

The rehearsal deletes a disposition in a subtransaction, verifies the gap, rolls the deletion back and checks the ledger again. It also rejects a duplicate source key and a polygon with the wrong SRID. A separate altered-manifest run stopped before database initialization. The foundation's 35 assertions also passed separately.

The full CSV rows, link evidence, geometry exceptions and review queue live in the disposable stage schema. Before a permanent import, specify durable retention for these records and separate original acquisition time from ingestion time for historical snapshots. This runner has no promotion command. The receipt proves source accounting for a fixed release, without establishing real-world completeness or legal eligibility.
