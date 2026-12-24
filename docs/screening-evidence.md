# Arlington residency rule research

Checked 2026-12-24 CT · Research only · Screening blocked

## Authority and scope

[City code index and pending codification list](https://www.arlingtontx.gov/Government/City-Government/City-Secretary/City-Charter-Code-of-Ordinances) warns the online copy is for reference. The [Miscellaneous Offenses chapter](https://www.arlingtontx.gov/files/assets/city/v/3/city-secretary/documents/city-code-of-ordinances/miscellaneous-offenses-chapter.pdf) identifies Ordinance 06-058, adopted June 13, 2006. Read Article I, §1.12 A–E, printed pages I-9 through I-11. Chapter amendment 24-029 concerns City Plaza. No later §1.12 amendment was identified on the index. Confirm the official version before activation.

The ordinance addresses permanent and temporary residence for the defined habitual-offender group. Subsections A and C.1 address qualifying convictions or deferred adjudications and 90-day verification evidence. Do not infer individual applicability from registration alone. Permanent residence uses 14 consecutive days or more. Temporary residence includes two distinct tests away from the permanent address or residence, 14 days aggregated over a calendar year or routine stays totaling at least four days in a month, consecutive or otherwise. Subsection E addresses compliant prior residence, later facility opening and incorrect registry information. Leave individual eligibility, defenses and separate supervision conditions to individual review.

## Candidate categories

The City refers to zoning definitions. [UDC](https://www.arlingtontx.gov/files/assets/city/v/8/city-secretary/documents/city-code-of-ordinances/unified-development-code-chapter.pdf) use labels support this mapping. [26-019](https://www.arlingtontx.gov/files/assets/city/v/1/city-secretary/documents/city-code-of-ordinances/adopted-ordinances-not-yet-codified/unified-development-code-ord.-26-019.pdf) adds §12.8 for form-based zoning. The detailed leads below come from [historical City materials](https://arlingtontx.granicus.com/MetaViewer.php?clip_id=1581&meta_id=186224) and a [secondary transcription](https://corpuslaw.us/city/TX-ARLINGTON/ordinances/12.3-definitions-of-general-land-use-categories). Verify operative §§12.3.2–3 and the cross-reference with the City. No automatic classifications.

| Import label | §1.12 B category | Review evidence |
|---|---|---|
| park | Public park | Check public agency ownership or operation and general access. Exclude planted street medians. Resolve standalone playgrounds and shared land. |
| school | Public or private school | Check compulsory education, pre-K through secondary use, church schools and related programs. Prove both sectors covered independently. |
| daycare | Daycare center | Check state authorization, more than six recipients, family setting, care under 24 hours and school exclusions. Resolve home care and adult-only centers with the City. |

Other uses require evidence of a qualifying use. Retain uncertain candidates near municipal edges pending confirmation of cross-border treatment. Assess housing only within Arlington.

## Measurement contract

Section C.2 requires straight-line minimum separation in feet from the residential property's outer line to the closest qualifying premises line. Multiple residences on one property share the nearest premises property line. Verify the complete site on each side and remove internal lot seams only with evidence. Require review for uncertain shared parcels, overlaps, containment, holes, missing geometry and unverified parcel matches. Address points, centroids, entrances, building edges and travel routes cannot establish the result.

The [historical police FAQ](https://apdtest.arlingtontx.gov/sexoffen/ordinance/SexOffenderResidencyFAQs.htm) treats 1,000 feet as inclusive. Include equality in candidate retrieval. The current QA view rejects both definitive outcomes at equality. Keep equality and any uncertainty interval touching the threshold under review. Validate units, projection effects, survey accuracy and the City's boundary convention before use. The two-foot synthetic fixture is an example only. The existing QA view compares filled polygons and may disagree with boundary distance for containment. Resolve these cases before enabling a rule.

C.3 specifies annual map review and public availability at APD. Acquire the current map and vintage, reconcile against the model and investigate discrepancies before activation. Require current completeness evidence for all categories, documented decisions on unresolved candidates, complete residential footprints and verified premises. Never treat a missing result as clearance.

## Repeatable checks

Run from the repository root. The example uses the local AHP socket. Both scripts use read-only transactions. The first reports counts and always identifies this stage as blocked. The second uses only synthetic shapes.

```bash
for script in screening_preflight test_screening_geometry; do
  /usr/lib/postgresql/17/bin/psql -X -w -v ON_ERROR_STOP=1 \
    -h "$HOME/.local/share/ahp/socket" -p 55432 -d ahp -f "sql/$script.sql" || break
done
```

Use the socket and port for the intended test cluster. No rule, measurement or result is inserted.

## Draft records requests

[Police records](https://www.arlingtontx.gov/City-Services/Public-Safety/Police-Department/Police-Records/File-an-Open-Records-Request)

> Please provide the most recent prohibited-area map maintained under Miscellaneous Offenses §1.12 C.3, its last annual review date and any existing digital layers, facility lists, metadata or written measurement procedures used to produce it. Please include existing guidance on shared sites, multiple lots, facilities beyond city limits and exact threshold cases. No registrant records or personal information are requested. Electronic copies preferred. Please advise before incurring fees.

[City Secretary](https://www.arlingtontx.gov/Government/City-Government/City-Secretary)

> Please provide the current official text of Miscellaneous Offenses §1.12, any adopted amendments awaiting codification, and the applicable zoning definitions for public park, public or private school and daycare center. Please include any existing interpretations identifying the controlling zoning edition or addressing playgrounds, preschool programs, home day care and adult-only centers. Electronic copies preferred. Please advise before incurring fees.
