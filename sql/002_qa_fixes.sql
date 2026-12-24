-- AHP 2026-12-23. Assess the latest category evidence conservatively.
ALTER TABLE screening_rule ADD COLUMN required_categories text[] NOT NULL DEFAULT '{}';
CREATE VIEW v_qa_unsupported_results AS
SELECT s.run_id,s.property_id,s.parcel_id,s.status
FROM screening_result s JOIN screening_run r USING(run_id)
JOIN screening_rule u USING(rule_id,rule_version)
JOIN parcel p USING(parcel_id)
WHERE s.status<>'REVIEW_REQUIRED' AND (
 r.uncertainty_ft IS NULL OR
 (s.status='IN_MODELED_RESTRICTION' AND (
    s.min_distance_ft+r.uncertainty_ft>=u.distance_ft OR
    s.min_distance_ft IS DISTINCT FROM (
      SELECT min(m.distance_ft) FROM measurement m
      JOIN rule_facility rf ON rf.facility_id=m.facility_id
       AND rf.rule_id=r.rule_id AND rf.rule_version=r.rule_version AND rf.covered='YES'
      JOIN facility_premises fp ON fp.facility_id=m.facility_id AND fp.premises_no=m.premises_no
      WHERE m.run_id=r.run_id AND m.parcel_id=s.parcel_id
       AND abs(m.distance_ft-ST_Distance(p.geom,fp.geom))<0.000001)))
 OR (s.status='NO_MODELED_CONFLICT' AND (
    r.search_radius_ft<u.distance_ft+r.uncertainty_ft
    OR s.min_distance_ft<=u.distance_ft+r.uncertainty_ft
    OR cardinality(u.required_categories)=0
    OR EXISTS (
      SELECT FROM unnest(u.required_categories) need(category)
      WHERE NOT coalesce((
        SELECT bool_and(fc.rating='COMPLETE_VERIFIED') FROM facility_coverage fc
        WHERE (fc.rule_id,fc.rule_version,fc.category)=(u.rule_id,u.rule_version,need.category)
          AND fc.as_of=(SELECT max(f.as_of) FROM facility_coverage f
            WHERE (f.rule_id,f.rule_version,f.category)=(u.rule_id,u.rule_version,need.category))
      ),false))
    OR EXISTS (
      SELECT FROM facility f WHERE f.category=ANY(u.required_categories)
      AND NOT EXISTS (SELECT FROM rule_facility x WHERE x.facility_id=f.facility_id
        AND (x.rule_id,x.rule_version)=(u.rule_id,u.rule_version) AND x.covered='NO')
      AND NOT EXISTS (SELECT FROM facility_premises fp WHERE fp.facility_id=f.facility_id))
    OR EXISTS (
      SELECT FROM facility_premises fp
      WHERE ST_DWithin(fp.geom,p.geom,u.distance_ft+r.uncertainty_ft)
      AND NOT EXISTS (SELECT FROM rule_facility x WHERE x.facility_id=fp.facility_id
        AND (x.rule_id,x.rule_version)=(u.rule_id,u.rule_version) AND x.covered='NO'))
    OR EXISTS (
      SELECT FROM measurement m WHERE m.run_id=r.run_id AND m.parcel_id=s.parcel_id
      AND m.distance_ft<=u.distance_ft+r.uncertainty_ft
      AND NOT EXISTS (SELECT FROM rule_facility x WHERE x.facility_id=m.facility_id
        AND (x.rule_id,x.rule_version)=(u.rule_id,u.rule_version) AND x.covered='NO'))
  ))
);
-- Only supported results may contribute to a modeled lead.
CREATE VIEW v_master_inventory AS
WITH active AS (
 SELECT s.*,q.run_id IS NOT NULL AS unsupported FROM screening_result s
 JOIN screening_run r USING(run_id)
 LEFT JOIN v_qa_unsupported_results q USING(run_id,property_id,parcel_id)
 WHERE r.is_current
), rollup AS (
 SELECT p.property_id,min(s.min_distance_ft) AS min_distance_ft,
 CASE WHEN p.jurisdiction_scope LIKE 'OUTSIDE%' THEN NULL
 WHEN p.jurisdiction_scope<>'IN_ARLINGTON' THEN 'REVIEW_REQUIRED'
 WHEN count(s.status)=0 THEN 'NOT_SCREENED'
 WHEN NOT p.footprint_complete OR bool_or(pp.confidence<>'VERIFIED' OR s.unsupported OR s.status='REVIEW_REQUIRED')
 OR count(s.status)<>count(DISTINCT pp.parcel_id)*(SELECT count(*) FROM screening_run WHERE is_current)
 THEN 'REVIEW_REQUIRED'
 WHEN count(DISTINCT s.status)>1 THEN 'MIXED' ELSE min(s.status) END AS screening_status
 FROM property p LEFT JOIN property_parcel pp USING(property_id)
 LEFT JOIN active s USING(property_id,parcel_id) GROUP BY p.property_id
)
SELECT p.*,r.min_distance_ft,r.screening_status,'NOT_ASSESSED'::text AS individual_eligibility,
 coalesce((SELECT CASE WHEN count(DISTINCT availability)=1 THEN min(availability) END
 FROM opportunity o WHERE o.property_id=p.property_id AND observed_at<=now() AND expires_at>now()),'UNKNOWN') AS availability,
 coalesce((SELECT CASE WHEN count(DISTINCT finding)=1 THEN min(finding) END
 FROM policy_evidence e WHERE e.property_id=p.property_id AND observed_at<=now() AND expires_at>now()),'UNKNOWN') AS applicant_acceptance
FROM property p JOIN rollup r USING(property_id);
CREATE VIEW v_candidate_opportunities AS
SELECT m.*, CASE WHEN screening_status='NO_MODELED_CONFLICT' THEN 'SCREENED_LEAD'
 ELSE 'NEEDS_GEOGRAPHIC_REVIEW' END AS lead_tier
FROM v_master_inventory m WHERE availability='AVAILABLE'
 AND screening_status IN ('NO_MODELED_CONFLICT','MIXED')
 AND applicant_acceptance<>'RESTRICTED_BY_POLICY';
