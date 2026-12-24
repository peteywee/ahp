# Facility boundary audit · 2026-12-24

Draft PR #8, reviewed from 27304613557ea5f1d2dcdc37dd28d8c54d8fbd08. No property screening. The initial 13 files matched the checked tree. No GitHub checks, review threads or reviews were recorded at the inspected head. No automated merge or approval.

## What was established

**Parks.** Using the City's [BaseMap layer 15](https://gis2.arlingtontx.gov/agsext2/rest/services/BaseMap/BaseMap/MapServer/15), [environmental layer 3](https://gis2.arlingtontx.gov/agsext2/rest/services/OpenData/OD_Environmental/MapServer/3), [ParksAmenity layer 5](https://gis2.arlingtontx.gov/agsext2/rest/services/Parks/ParksAmenity/MapServer/5) and [Query layer 8](https://gis2.arlingtontx.gov/agsext2/rest/services/Query/MapServer/8), all 103 Cartegraph keys and corresponding GeoJSON shapes matched. These publications may reuse one underlying dataset. The last two responses were identical. Status values were Open for 89 and UNDV for 14. No interpretation of access codes was assumed.

The independent read-only PostGIS check in EPSG:2276 and the source-coordinate GDAL check both found 102 with positive-area base parcel intersections and zero exactly equal base parcels. [Rotary Dream Park](https://www.arlingtontx.gov/Parks-Places/Parks-Trails/Park-Finder/Rotary-Dream-Park) is the sole no-overlap exception. Preserve the published outline and request right-of-way and site documentation. Of the 132 historical points, 69 intersect open interiors and one an UNDV interior. The 62 remaining points comprise 34 named in-city, 24 unnamed in-city and four outside. Four exact names point to non-containing outlines. Do not move those points. Check linear park segments, current names, access and municipal ownership.

**Schools.** Of 104 city school points, 65 agreed with the TEA point and street address on a base parcel. Only 59 remain after flagging shared sites, scope and directory issues. These are parcel leads only. Review flags overlap. Among the older 101 school points, 74 share a base parcel with one City school, six with multiple schools and 21 lack a unique interior association to any City school. A shared parcel does not establish identity. Only the two private school records marked with Arlington physical locations produced physical address leads. The 17 mailing-only records were retained without assignment.

- The [Blanton closure vote](https://www.aisd.net/district-news/arlington-isd-board-votes-to-close-blanton-elementary/) explains why absence from a newer directory deserves review. Confirm current use before excluding the site.
- [Carter and Rodriguez](https://www.aisd.net/bond2019/campus-projects/carter/) demonstrate that reusing a campus ID cannot carry forward an old footprint. Confirm both sites separately.
- TexasWorks has a changed name. Obtain site evidence for the current campus. Three municipal records have both points outside the saved city boundary. One additional TEA-only in-city point needs jurisdiction review. Retain every exception.

**Childcare.** Of 204 Arlington-addressed operations, 193 were linked as historical leads and 11 were additional operation IDs. Three of the latter have City inspection address leads. For 39 operations, the unique address and every matching City point agreed on one in-scope base parcel. Points can represent kitchens or playgrounds. The one unmatched historical center has six City rows at the same address, including repeated component records. Its HHSC operation remains unresolved. Do not infer closure or licensing from those rows. Request dated permit histories and authorized site plans. Keep home-care details local.

## Replay and integrity

Run the [pinned evidence installer](evidence-batch.md) for this revision to add the two post-refresh steps to the existing weekly user service. Existing different systemd files are refused. To check a populated evidence snapshot manually from this checkout, run the following as its owner.

```bash
/usr/bin/python3 -IB bin/boundary-review fetch &&
/usr/bin/python3 -IB bin/boundary-review check
```

The first step compares extra public layers before replacing the private park cache. The second replays the pinned source report, checks the cache and parcel manifest, and scans 109,660 original parcels. It excludes all 61 quarantined geometries, including four short rings that can produce GDAL warnings. Only base parcels enter point containment and polygon intersections. Shared boundaries are not interior matches. Output stays in ~/.local/state/ahp-evidence/boundary-review.json with review flags, IDs, hashes and timestamps. The review has its own atomic publication. A successful source refresh can precede a failed boundary check. Require the service result, matching snapshot IDs and current timestamps before using the report. Staged data is never promoted to the application database.

The audit tightened identity checks, duplicate operation number handling, source CRS checks, symlink rejection and state-specific private-school address handling. Local tests used a disposable database and real agency downloads. The 23 sorted table hashes matched before and after. The application still lacks approved premises and coverage evidence. No municipal map or certification was obtained and no external records requests were sent.
