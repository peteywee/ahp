# Pre-import checkpoint

Updated 2026-12-23 CT

The v0.6.0 archive hash and exact reconciliation are in reconciliation.json. The v2.1 tools remain alongside the preserved offline workspace. Reuse existing captures. Do not refresh GIS data for database setup.

| Source or output | Reference count |
|---|---:|
| City parcel records | 109,660 |
| City land-use records | 109,660 |
| Apartment community source records | 346 |
| Source-designated single-family rows | 98,349 |
| Apartment community candidates | 252 |
| Main inventory (all unscreened) | 98,601 |
| Review queue | 2,516 |
| Facility points | 427 |
| Single parcel point matches | 243 |
| No parcel point match | 184 |
| Verified premises | 0 |
| Exploratory distance pairs | 12 |

## Before importing

1. Confirm the local server, signed-off source hashes, empty application tables and fresh test receipt. Preserve raw records and their source IDs. Verify the actual ID types before mapping to bigint. Keep original source identifiers in attrs. Define stable property keys and a reviewed crosswalk from source categories. Retain raw fields, group apartments by community, and retain individual mobile-home lots when supported.
2. Reconcile source counts and dispositions per snapshot. Keep review records distinct from confirmed inventory. Check source ID sets independently of row counts. Never assume a parcel point match verifies a facility footprint.
3. Check CRS metadata before transformation. The v0.6 parcel snapshot uses EPSG:4326. Transform coordinates with ST_Transform to EPSG:2276, then normalize polygons with ST_Multi. Reject missing, empty or invalid geometries. Never relabel degrees as feet. Verify municipal enclaves, touching parcels and boundary crossings with fixtures.
4. Confirm no data loss on a disposable import before writing a persistent database. Do not promote pilot results into current screening runs.

## Remaining design limits

The SQL is a new candidate schema derived from the proposed QA patch and fixtures. It does not prove source completeness or legal eligibility. QA is evaluated against current evidence, without historical snapshot isolation. Test the loader, validate all run references, establish approved facility categories, coverage freshness, premises completeness, measured uncertainty and authoritative rules before any live run. Candidate views are internal diagnostics. The base tables can hold unsupported staged results. The inventory view routes unsupported results to review. Establish read-only publication permissions separately before sharing. No production publication is authorized by passing synthetic tests.
