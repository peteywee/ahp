-- 2026-12-24. One aggregate and one row per source point in a single snapshot.
-- Run through bin/audit-facilities in a read-only transaction.
WITH points AS MATERIALIZED (
 SELECT s.object_id AS ordinal,s.attrs,f.facility_id,f.category,f.name,
        ST_X(fp.point) AS x,ST_Y(fp.point) AS y,ST_Transform(fp.point,2276) AS pt,
        d.disposition
 FROM ahp.source_row s
 LEFT JOIN ahp_store.facility_point fp USING(source_row_id)
 LEFT JOIN ahp.facility f USING(facility_id)
 LEFT JOIN ahp.source_disposition d USING(source_row_id)
 WHERE s.snapshot_id='facility'
), links AS (
 SELECT q.ordinal, jsonb_agg(jsonb_build_array(p.tax_parcel_id,
       s.attrs#>>'{attributes,TaxParcelType}',ST_Contains(p.geom,q.pt),
       l.original->>'jurisdiction_status') ORDER BY p.tax_parcel_id) AS matches
 FROM points q JOIN ahp.parcel p ON ST_Intersects(p.geom,q.pt)
 JOIN ahp.source_row s ON s.source_row_id=p.source_row_id
 JOIN ahp_store.source_ledger l ON l.source_row_id=p.source_row_id
 GROUP BY q.ordinal
), addresses AS (
 SELECT q.ordinal,jsonb_agg(jsonb_build_array(l.original->>'parcel_id',
    l.original->>'jurisdiction_status',p.parcel_id IS NOT NULL) ORDER BY l.source_row_id) AS candidates
 FROM points q JOIN ahp_store.source_ledger l
 ON l.source_kind='city_parcel' AND q.category='daycare'
 AND upper(btrim(l.original->>'address'))=upper(nullif(btrim(q.attrs->>'addr'),''))
 LEFT JOIN ahp.parcel p ON p.source_row_id=l.source_row_id
 GROUP BY q.ordinal
), homes AS (
 SELECT h.property_id,h.footprint_complete,
        count(pp.parcel_id) AS parts,
        bool_or((l.original->>'jurisdiction_status') IS DISTINCT FROM 'IN_SCOPE') AS scope_issue
 FROM ahp.property h LEFT JOIN ahp.property_parcel pp USING(property_id)
 LEFT JOIN ahp.parcel p USING(parcel_id)
 LEFT JOIN ahp_store.source_ledger l USING(source_row_id)
 GROUP BY h.property_id
)
SELECT jsonb_build_object(
 'points',(SELECT jsonb_agg((to_jsonb(q)-'pt')||jsonb_build_object('matches',coalesce(m.matches,'[]'::jsonb),
            'address_leads',coalesce(a.candidates,'[]'::jsonb))
                           ORDER BY q.ordinal) FROM points q LEFT JOIN links m USING(ordinal) LEFT JOIN addresses a USING(ordinal)),
 'checks',jsonb_build_array(
  (SELECT count(*) FROM ahp.source_row),(SELECT count(*) FROM ahp.source_disposition),
  (SELECT count(*) FROM ahp.v_qa_unreconciled_rows),(SELECT count(*) FROM ahp.facility),
  (SELECT count(*) FROM ahp_store.facility_point),(SELECT count(*) FROM ahp.parcel),
  (SELECT count(*) FROM ahp_store.geometry_quarantine),(SELECT count(*) FROM ahp_store.review),
  (SELECT count(*) FROM ahp.facility_premises),(SELECT count(*) FROM ahp.facility_coverage),
  (SELECT count(*) FROM ahp.screening_rule),(SELECT count(*) FROM ahp.screening_run),
  (SELECT count(*) FROM ahp.measurement),(SELECT count(*) FROM ahp.screening_result),
  (SELECT count(*) FROM ahp.rule_facility),
  (SELECT count(*) FROM ahp.source_snapshot WHERE manifest_sha256='9391c1385ffca8238bf7cdef2c2449683f8a10c5156b2b480d754106d95fb7b2')),
 'housing',(SELECT jsonb_build_object('records',count(*),'links',sum(parts),
   'missing_links',count(*) FILTER(WHERE parts=0),'multiple_links',count(*) FILTER(WHERE parts>1),
   'scope_issues',count(*) FILTER(WHERE scope_issue),'complete',count(*) FILTER(WHERE footprint_complete)) FROM homes)
)::text
