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

## Discrepancy replay · 2026-12-24

The Linux run at 11:58 CST restored four missing inputs, passed source verification and completed the service. The weekly timer was active. The following additional checks ran in isolation on snapshot 15cfae30… with the same original source and boundary summaries as Linux snapshot c8752a84…. The snapshots differ. Recalculate locally before relying on row-level results. The weekly check writes the new groups under summary.batch and preserves all prior flags.

### Schools

Of 104 municipal sites, 59 retained unflagged leads and 7 additional sites had both points inside one in-scope parcel after expanding only terminal BLV, PWY and PLC tokens to BLVD, PKWY and PL. The seven are Lamar, Venture, Nichols, Hill, Morton, Beckham and Trinity Leadership. The other 38 need review. Shared parcels, unit numbers, directionals, campus changes and missing directory entries are never resolved by abbreviation. The separate in-city TEA record for Winfree Academy Grand Prairie needs jurisdiction evidence. All 19 private records remain under review.

### Childcare

The 194 historical points include 156 without a usable base parcel hit. One of those lacks an exact operation link. For the 193 linked points, 155 lack a hit, 21 fall on a different parcel from a unique address, 9 lack a unique address comparison and 8 agree. The 11 additional operations remain separate. Do not reposition points.

Across all 204 operations, City components agree with a unique parcel address in 49 cases after suffix expansion, including cases with conflicting historical evidence. Exclusive groups account for all records below. The historical-only and city-only groups describe available point evidence. Component matches do not establish a license.

| Evidence | Count |
|---|---:|
| Both point sources agree | 2 |
| City only, no linked history | 3 |
| City agrees, historical point misses | 41 |
| Historical only | 6 |
| Different parcel | 21 |
| City point review | 3 |
| Historical point misses, no City points | 83 |
| Address needs review | 40 |
| Address alone | 5 |

### Park outlines

All 103 match across four City publications. The EPSG:2276 grid area divided by 43,560 is within 0.05 acre of the published value for 99. This tolerance is a review heuristic for tenths of an acre. No legal tolerance or survey accuracy is implied.

| Park | Grid acres | GIS acres |
|---|---:|---:|
| Marrow Bone Spring Linear Park | 11.522570 | 11.2 |
| Senter Park | 3.534345 | 3.4 |
| Centennial Park | 21.951302 | 21.9 |
| Northwest Sports Center Natural Area | 173.049398 | 173.1 |

The 62 historical misses include 24 unnamed, 4 outside, 30 other named and 4 with exact names outside their outlines. Grid gaps from historical point to namesake outline are 11.07 ft at Richard Greene, 24.78 at Al Rollins, 111.39 at Fish Creek and 458.21 at Doug Russell. These diagnostics cannot establish property screening distances. [Doug Russell's City listing](https://www.arlingtontx.gov/Parks-Places/Parks-Trails/Park-Finder/Doug-Russell-Park) reports 12.6 acres while GIS reports 2.8. Keep this discrepancy even though the geometry passes the GIS area check. The [Helen Wessler site exchange](https://www.arlingtontx.gov/Parks-Places/Parks-Trails/Park-Finder/Helen-Wessler-Park) requires separate site history. The replacement outline measures 5.097 acres, consistent with the published 5.1. Its GIS status is UNDV.

No operational records, private addresses or raw agency responses belong in Git. Preserve original points and quarantine. Zero premises approved. Screening stays blocked.

## Land records and permit indexes · 2026-12-24

The weekly fetch now checks [Tarrant appraisal polygons](https://mapit.tarrantcounty.com/arcgis/rest/services/Dynamic/TADParcels/MapServer/0), [City issued permits](https://gis2.arlingtontx.gov/agsext2/rest/services/OpenData/OD_Property/MapServer/1), [HHSC issuance fields](https://data.texas.gov/d/bc5r-88dy) and [City park acquisition metadata](https://gis2.arlingtontx.gov/agsext2/rest/services/Parks/ParksFacility/MapServer/9). Use the existing pinned installer. The private record-sources.json cache supersedes park-source.json for new runs. The previous file is left intact. Only use boundary-review.json after successful service completion, matching snapshot, current script digest and matching cache hashes. Partial refreshes can leave older reports on disk.

The local replay scanned 109,660 parcels and kept 61 quarantined. The additional records are leads. A 99% comparison requires the intersection to cover at least 99% of both projected polygons in EPSG:2276, with exactly one qualifying county feature. Lower overlaps remain visible. This is a diagnostic threshold selected for triage. Never use it to replace a boundary, join title records automatically or determine screening eligibility.

- **Land.** The public query filters Arlington owner strings for Arlington, ISD, I S D, school or education. It includes unrelated owners and omits other entities, private sites and some leased facilities. Among 2,056 county candidates, 582 intersected comparison features and 324 had populated nonzero instrument fields. Numeric city parcel IDs and county account numbers are separate namespaces. The private records.parcel_to_county index maps a city tax ID to county feature IDs with city overlap fraction, county overlap fraction and the threshold flag. records.county holds lookup fields. Review recorded instruments, amendments, plats and leased extents via the [County Clerk](https://tarrant.tx.publicsearch.us/). An instrument field is not a deed review.
- **Schools.** 30 municipal school records on 28 distinct parcels met the polygon comparison. 18 also passed the original or suffix address check. 25 school records had a finaled permit lead. [AISD's April 2015 materials](https://www.aisd.net/bond/wp-content/files/sites/102/2017/10/BOND_cboc-meeting-materials_20150406.pdf) show historic plans for Arlington, Bowie, Lamar, Martin, Sam Houston and Juan Seguin. Flags use district and campus names. The PDF was reviewed through its public index, without georeferencing or current plan authentication. Obtain current dated exterior campus limits and changes by campus ID, including shared sites.
- **Childcare.** All 204 operations linked by state ID and operation number. The batch includes 127 full permits, 6 initial, 50 registered and 21 listed. 12 have a conditions flag. Six points agree with an address parcel, one is ambiguous, one is outside the region and 196 lack coordinates. Eight address parcels met the polygon comparison. Two operations have finaled permit leads. Municipal construction permits do not determine licensed space. For missing premises evidence, [HHSC guidance](https://fhb.hhs.texas.gov/handbooks/child-care-regulation-handbook/8100-information-general-release) directs requests to OpenRecordsRequest@hhsc.state.tx.us. Request only releasable exterior extent, effective dates and amendments keyed by operation number. Keep home details local.
- **Parks.** The fifth publication matches 103 outlines. 101 overlap filtered county candidates and 13 meet the comparison threshold. Doggie Depot and SJ Mayfair South Park Site have no match in this subset. Acquisition values are 102 code 1 and one code 5 at Helen Wessler. No code meaning was inferred. Request the acquisition instrument, dedication, exchange, easement and current exterior exhibit by Cartegraph key. No requests have been sent.

All results are snapshot-specific. The 95 permits include expired and void records. Only finaled records with a final date, parcel ID and matching single in-scope point interior can produce permit leads. No facility identity or occupancy is inferred. Counts overlap across checks. Never publish raw records or release individual cases from review based on this report.
