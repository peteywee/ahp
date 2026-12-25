# Arlington evidence refresh

Updated 2026-12-24 CT · Staging only · Property screening blocked

## Run

The installer and each refresh check three ordinance PDFs and the facility parcel candidate CSV before network access. Missing files are recovered only from the checksum-pinned local v0.6.0 ZIP in ~/projects/arlington-public-data-v0.2.0, ~/projects or ~/ahp. Existing changes stop recovery. Run `/usr/bin/python3 -IB bin/evidence-batch recover` for offline recovery alone. Verification never repairs files.

On Debian 13 use the AHP owner account with curl, python3-gdal and the original ~/ahp/current release with its pinned MANIFEST.json. From a reviewed Git checkout, run `/usr/bin/python3 -IB bin/evidence-batch refresh` for a public-source pull or `/usr/bin/python3 -IB bin/evidence-batch verify` for offline replay. No database connection is opened. Each public request is limited to 18 seconds and 15 MB. No local addresses or coordinates are submitted. Source URLs use a fixed region or county.

To install the optional weekly check from an exact reviewed commit, use the following from the repository root with the full commit ID in the shell variable rev.

```bash
set -o pipefail
git show "$rev:bin/enable-evidence" | bash -s -- "$rev"
```

This immediately stages data and replays the results before enabling a Sunday 06:00 Central user timer with up to five minutes of jitter and catch-up. Keep Linux awake for the initial check. The timer is independent of database backups. A failed service may leave an older successful receipt. Inspect the latest service result and timestamp together.

```bash
systemctl --user show ahp-evidence.service -p Result -p ExecMainStatus
journalctl --user -u ahp-evidence.service -n 15 --no-pager
~/.local/share/ahp-evidence/current/bin/evidence-batch verify
systemctl --user list-timers ahp-evidence.timer --no-pager
```

Pause with `systemctl --user disable --now ahp-evidence.timer`. Failed checks require review. The job does not send notifications or records requests. Keep ~/.local/state/ahp-evidence private. latest.json points to the most recent validated batch. Each content-addressed folder includes response files, a review queue and a receipt. Identical batches reuse storage. Stop before a ninth distinct edition and review retention. No database backups are created or rotated. A changed agency ID set or selected total on subsequent refreshes, altered pinned inputs, failed ID reconciliation or invalid geometry stops publication. An unchanged ID does not prove unchanged attributes. Snapshots represent a retrieval interval across agencies, with no guarantee of simultaneous upstream state.

## Findings on the 2026-12-24 research copy

1. Schools. City OpenData OD_Community layer 20 returned 104 points. All matched a unique TEA 2024–25 locator record by uppercase trimmed name and site street address. 103 matched a campus ID in the partial 2026–27 AskTED workbook. A separate overlay of 243 TEA points in the study envelope placed 102 strictly inside the municipal polygon, of which 101 had current-directory IDs. Investigate boundary and vintage differences. The NCES 2023–24 private survey yielded two Arlington physical-location entries and 17 additional mailing-only leads. Do not interpret them as a census.
2. Childcare. HHSC dataset bc5r-88dy returned 1,035 Tarrant rows. Four relevant operation types gave 1,006, including 204 with Arlington city text. This field is not a boundary test. Of 194 historical rows, 193 had distinct operation IDs with matching name, address and type, active flag Y and temporary closure NO. One lacked an exact address lead. City layer 8 returned 339 inspection-related points. 212 matched addresses associated with 47 distinct operations. Repeated inspections, kitchens and playgrounds cannot be counted as unique facilities.
3. Parks. BaseMap layer 15 returned 103 valid polygon or multipolygon features with matching object ID inventory. Of 132 historical points, 70 fell inside 68 distinct features and 62 had no interior match. No boundary touches were observed. Do not infer closure, legal coverage or exclusion from a mismatch.
4. Premises. Keep every crosswalk under review. The earlier parcel audit and this refresh are independent. Compare the candidate record IDs to the agency records and obtain site evidence for campus extent, leases, shared parcels, operating status and access. No geometry is promoted.
5. Authority. The published §1.12, UDC and 26-019 PDFs matched the original three local copies byte for byte. UDC PDF pages 497, 498 and 505 cover the relevant definitions. The job checks local PDF hashes and the index's PDF link list. It cannot detect a PDF replaced at an unchanged URL or certify legal currency. Use the [draft records requests](screening-evidence.md#draft-records-requests) to obtain official confirmation and the current prohibited-area map. Store responses separately for review.
6. Engine. Run sql/test_screening_geometry.sql and sql/test_evidence_gates.sql on a disposable PostGIS database with ON_ERROR_STOP. The 15 geometry checks and 17 synthetic logic cases exercise proposed handling only. They do not implement a live screening rule. PostgreSQL application row hashes matched across all 23 tables before and after the lab checks.

## Source entry points

- [City public schools](https://gis2.arlingtontx.gov/agsext2/rest/services/OpenData/OD_Community/MapServer/20), [childcare](https://gis2.arlingtontx.gov/agsext2/rest/services/OpenData/OD_Community/MapServer/8), [park property](https://gis2.arlingtontx.gov/agsext2/rest/services/BaseMap/BaseMap/MapServer/15)
- [TEA geographic data](https://tea.texas.gov/families-and-students/school-district-locator/geographic-data), [AskTED](https://tealprod.tea.state.tx.us/Tea.AskTed.Web/Forms/tsdindex2027.aspx), [NCES PSS](https://nces.ed.gov/surveys/pss/pssdata.asp)
- [Texas HHSC operations](https://data.texas.gov/See-Category-Tile/HHSC-CCL-Daycare-and-Residential-Operations-Data/bc5r-88dy)

Exact query URLs and source hashes are recorded locally. Fixed school editions are cached and require an explicit version review for replacement. Confirm private schools, nearby jurisdictions, missing operations and recent openings independently. No pass on this page authorizes property screening.

[Boundary audit and discrepancy queues](boundary-review.md)
