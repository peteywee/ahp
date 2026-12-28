-- Arlington §1.12 research checkpoint, 2026-12-24. Never authorizes a run.
-- psql -X -v ON_ERROR_STOP=1 -d ahp -f sql/screening_preflight.sql
BEGIN READ ONLY;
SET LOCAL statement_timeout = '20s';
SET LOCAL search_path = pg_catalog, public;
WITH expected(category) AS (VALUES ('park'), ('school'), ('daycare')),
categories AS (SELECT category FROM expected UNION SELECT category FROM ahp.facility),
premises AS (SELECT DISTINCT facility_id FROM ahp.facility_premises)
SELECT c.category, count(f.facility_id) AS candidates,
       count(p.facility_id) AS with_geometry,
       count(f.facility_id)-count(p.facility_id) AS missing_geometry,
       CASE WHEN e.category IS NULL THEN 'UNMAPPED' ELSE 'REVIEW_REQUIRED' END AS disposition
FROM categories c LEFT JOIN expected e USING(category)
LEFT JOIN ahp.facility f USING(category) LEFT JOIN premises p USING(facility_id)
GROUP BY c.category,e.category ORDER BY c.category;
SELECT 'BLOCKED_PENDING_CITY_AND_PREMISES_REVIEW' AS screening,
       (SELECT count(*) FROM ahp.facility_coverage) AS coverage_records,
       (SELECT count(*) FROM ahp.property WHERE NOT footprint_complete) AS incomplete_footprints,
       (SELECT count(*) FROM ahp.screening_rule) AS rules,
       (SELECT count(*) FROM ahp.screening_run) AS runs,
       (SELECT count(*) FROM ahp.screening_result) AS results;
ROLLBACK;
