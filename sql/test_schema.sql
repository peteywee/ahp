BEGIN;
SET LOCAL search_path=ahp,public;

CREATE FUNCTION pg_temp.expect(label text, ok boolean) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF ok IS TRUE THEN RAISE NOTICE 'PASS  %', label;
  ELSE RAISE EXCEPTION 'FAIL  %', label;
  END IF;
END $$;

CREATE FUNCTION pg_temp.must_fail(label text, expected text, expected_detail text, stmt text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  DECLARE cname text;
  BEGIN
    EXECUTE stmt;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS cname = CONSTRAINT_NAME;
    IF SQLSTATE<>expected OR (cname IS DISTINCT FROM expected_detail AND position(expected_detail in SQLERRM)=0) THEN
      RAISE EXCEPTION 'FAIL % unexpected % % %', label,SQLSTATE,cname,SQLERRM;
    END IF;
    RAISE NOTICE 'PASS  rejected: %  [%]', label, SQLERRM;
    RETURN;
  END;
  RAISE EXCEPTION 'FAIL  accepted: %', label;
END $$;

-- ---------- fixtures ----------
INSERT INTO source_snapshot
  (snapshot_id, authority, source_url, retrieved_at, row_count, manifest_sha256)
VALUES ('t/parcels', 'test', 'http://example.invalid', now(), 6, repeat('0', 64));

INSERT INTO source_row (snapshot_id, object_id, attrs)
SELECT 't/parcels', n, '{}'::jsonb FROM generate_series(1, 6) AS n;

-- Six 100 ft squares, 10,000 ft apart.
INSERT INTO parcel (source_row_id, tax_parcel_id, geom)
SELECT source_row_id, object_id::int,
       ST_Multi(ST_MakeEnvelope(object_id * 10000, 0, object_id * 10000 + 100, 100, 2276))
FROM source_row WHERE snapshot_id = 't/parcels';

INSERT INTO property
  (property_id, property_type, main_address, jurisdiction_scope, location_method, footprint_complete)
VALUES
  ('P_HIT',   'HOUSE',             '1 Test St', 'IN_ARLINGTON',    'test', true),
  ('P_CLEAR', 'HOUSE',             '2 Test St', 'IN_ARLINGTON',    'test', true),
  ('P_OUT',   'HOUSE',             '3 Test St', 'OUTSIDE_ENCLAVE', 'test', true),
  ('P_MIX',   'APARTMENT_COMPLEX', '4 Test St', 'IN_ARLINGTON',    'test', true),
  ('P_NONE',  'HOUSE',             '6 Test St', 'IN_ARLINGTON',    'test', true);

INSERT INTO property_parcel (property_id, parcel_id, link_method, confidence)
SELECT v.pid, p.parcel_id, 'test', 'VERIFIED'
FROM (VALUES ('P_HIT', 1), ('P_CLEAR', 2), ('P_OUT', 3),
             ('P_MIX', 4), ('P_MIX', 5), ('P_NONE', 6)) AS v(pid, tid)
JOIN parcel p ON p.tax_parcel_id = v.tid::text;

INSERT INTO screening_rule
  (rule_id, rule_version, citation, distance_ft, measurement_method, text_checked_on, required_categories)
VALUES ('R', '1', 'test rule', 1000, 'property line to property line', current_date, '{PUBLIC_PARK}');

INSERT INTO facility (facility_id, category, name) VALUES ('F1', 'PUBLIC_PARK', 'Test Park');

-- Two park pieces, each 300 ft east of parcels 1 and 4.
INSERT INTO facility_premises (facility_id, premises_no, geom, geom_source) VALUES
  ('F1', 1, ST_Multi(ST_MakeEnvelope(10400, 0, 10500, 100, 2276)), 'OTHER'),
  ('F1', 2, ST_Multi(ST_MakeEnvelope(40400, 0, 40500, 100, 2276)), 'OTHER');

INSERT INTO rule_facility VALUES ('R', '1', 'F1', 'YES', 'test');
INSERT INTO facility_coverage
VALUES ('R', '1', 'PUBLIC_PARK', 'TEST', current_date, 'COMPLETE_VERIFIED', 'test');

INSERT INTO screening_run
  (run_id, rule_id, rule_version, evaluated_at, code_version,
   uncertainty_ft, search_radius_ft, input_snapshots, is_current)
VALUES ('RUN1', 'R', '1', now(), 'test', 25, 1500, '{t/parcels}', true);

INSERT INTO measurement (run_id, parcel_id, facility_id, premises_no, distance_ft)
SELECT 'RUN1', p.parcel_id, f.facility_id, f.premises_no, ST_Distance(p.geom, f.geom)
FROM parcel p
JOIN facility_premises f ON ST_DWithin(p.geom, f.geom, 1500);

INSERT INTO screening_result
  (run_id, property_id, parcel_id, status, min_distance_ft, coverage_complete)
SELECT 'RUN1', v.pid, p.parcel_id, v.status, v.d, true
FROM (VALUES ('P_HIT',   1, 'IN_MODELED_RESTRICTION', 300::float8),
             ('P_CLEAR', 2, 'NO_MODELED_CONFLICT',    NULL),
             ('P_MIX',   4, 'IN_MODELED_RESTRICTION', 300),
             ('P_MIX',   5, 'NO_MODELED_CONFLICT',    NULL)) AS v(pid, tid, status, d)
JOIN parcel p ON p.tax_parcel_id = v.tid::text;

-- ---------- checks ----------
DO $$
BEGIN
  -- distances and derived statuses
  PERFORM pg_temp.expect('PostGIS finds two pairs, each exactly 300 ft apart',
    (SELECT count(*) = 2 AND min(distance_ft) = 300 AND max(distance_ft) = 300 FROM measurement));
  PERFORM pg_temp.expect('hit property shows IN_MODELED_RESTRICTION',
    (SELECT screening_status = 'IN_MODELED_RESTRICTION' FROM v_master_inventory WHERE property_id = 'P_HIT'));
  PERFORM pg_temp.expect('clear property shows NO_MODELED_CONFLICT',
    (SELECT screening_status = 'NO_MODELED_CONFLICT' FROM v_master_inventory WHERE property_id = 'P_CLEAR'));
  PERFORM pg_temp.expect('complex with one hit and one clear shows MIXED',
    (SELECT screening_status = 'MIXED' FROM v_master_inventory WHERE property_id = 'P_MIX'));
  PERFORM pg_temp.expect('in-city property with no result shows NOT_SCREENED',
    (SELECT screening_status = 'NOT_SCREENED' FROM v_master_inventory WHERE property_id = 'P_NONE'));
  PERFORM pg_temp.expect('property outside Arlington has a blank screening status',
    (SELECT screening_status IS NULL FROM v_master_inventory WHERE property_id = 'P_OUT'));
  PERFORM pg_temp.expect('eligibility is NOT_ASSESSED on every row',
    (SELECT bool_and(individual_eligibility = 'NOT_ASSESSED') FROM v_master_inventory));

  UPDATE property SET footprint_complete = false WHERE property_id = 'P_HIT';
  PERFORM pg_temp.expect('incomplete footprint shows REVIEW_REQUIRED and keeps the distance',
    (SELECT screening_status = 'REVIEW_REQUIRED' AND min_distance_ft = 300
     FROM v_master_inventory WHERE property_id = 'P_HIT'));
  UPDATE property SET footprint_complete = true WHERE property_id = 'P_HIT';

  -- writes the database must refuse
  PERFORM pg_temp.must_fail('result for a property outside Arlington', '23503', 'in_scope_only', $q$
    INSERT INTO screening_result (run_id, property_id, parcel_id, status, coverage_complete, reason_codes)
    SELECT 'RUN1', 'P_OUT', parcel_id, 'REVIEW_REQUIRED', false, '{TEST}'::text[]
    FROM parcel WHERE tax_parcel_id = '3' $q$);
  PERFORM pg_temp.must_fail('clear without complete coverage', '23514', 'clear_requires_coverage', $q$
    INSERT INTO screening_result (run_id, property_id, parcel_id, status, coverage_complete)
    SELECT 'RUN1', 'P_NONE', parcel_id, 'NO_MODELED_CONFLICT', false
    FROM parcel WHERE tax_parcel_id = '6' $q$);
  PERFORM pg_temp.must_fail('review status without a reason', '23514', 'review_requires_reason', $q$
    INSERT INTO screening_result (run_id, property_id, parcel_id, status, coverage_complete)
    SELECT 'RUN1', 'P_NONE', parcel_id, 'REVIEW_REQUIRED', false
    FROM parcel WHERE tax_parcel_id = '6' $q$);
  PERFORM pg_temp.must_fail('hit without a distance', '23514', 'hit_requires_distance', $q$
    INSERT INTO screening_result (run_id, property_id, parcel_id, status, coverage_complete)
    SELECT 'RUN1', 'P_NONE', parcel_id, 'IN_MODELED_RESTRICTION', true
    FROM parcel WHERE tax_parcel_id = '6' $q$);
  PERFORM pg_temp.must_fail('moving a screened property out of Arlington', '23503', 'in_scope_only', $q$
    UPDATE property SET jurisdiction_scope = 'OUTSIDE_EXTERIOR' WHERE property_id = 'P_HIT' $q$);
  PERFORM pg_temp.must_fail('a point used as facility premises', '22023', 'Geometry type', $q$
    INSERT INTO facility_premises (facility_id, premises_no, geom, geom_source)
    VALUES ('F1', 3, ST_SetSRID(ST_MakePoint(1, 1), 2276), 'OTHER') $q$);
  PERFORM pg_temp.must_fail('geometry in the wrong coordinate system', '22023', 'Geometry SRID', $q$
    INSERT INTO facility_premises (facility_id, premises_no, geom, geom_source)
    VALUES ('F1', 4, ST_Multi(ST_MakeEnvelope(0, 0, 1, 1, 4326)), 'OTHER') $q$);
  PERFORM pg_temp.must_fail('second current run for one rule', '23505', 'one_current_per_rule', $q$
    INSERT INTO screening_run (run_id, rule_id, rule_version, evaluated_at, code_version,
                               search_radius_ft, input_snapshots, is_current)
    VALUES ('RUN2', 'R', '1', now(), 'test', 1500, '{}', true) $q$);

  -- source ledger
  PERFORM pg_temp.expect('ledger reports 6 rows with no disposition',
    (SELECT rows_without_disposition = 6 FROM v_qa_unreconciled_rows WHERE snapshot_id = 't/parcels'));
  INSERT INTO source_disposition (source_row_id, disposition, reason)
  SELECT source_row_id, 'INCLUDED', 'test' FROM source_row WHERE snapshot_id = 't/parcels';
  PERFORM pg_temp.expect('ledger is clean once every row has a disposition',
    NOT EXISTS (SELECT 1 FROM v_qa_unreconciled_rows));
  PERFORM pg_temp.must_fail('second disposition for one source row', '23505', 'source_disposition_pkey', $q$
    INSERT INTO source_disposition (source_row_id, disposition, reason)
    SELECT source_row_id, 'EXCLUDED', 'test' FROM source_row
    WHERE snapshot_id = 't/parcels' LIMIT 1 $q$);

  -- QA view
  PERFORM pg_temp.expect('QA view is empty for a fully supported run',
    NOT EXISTS (SELECT 1 FROM v_qa_unsupported_results));

  UPDATE screening_run SET uncertainty_ft = NULL WHERE run_id = 'RUN1';
  PERFORM pg_temp.expect('unknown uncertainty flags all four results',
    (SELECT count(*) = 4 FROM v_qa_unsupported_results));

  UPDATE screening_run SET uncertainty_ft = 600 WHERE run_id = 'RUN1';
  PERFORM pg_temp.expect('search radius smaller than threshold plus uncertainty flags both clears',
    (SELECT count(*) = 2 AND bool_and(status = 'NO_MODELED_CONFLICT') FROM v_qa_unsupported_results));
  UPDATE screening_run SET uncertainty_ft = 25 WHERE run_id = 'RUN1';

  INSERT INTO facility_coverage
  VALUES ('R', '1', 'PUBLIC_PARK', 'TEST', current_date + 1, 'PARTIAL', 'test');
  PERFORM pg_temp.expect('downgraded coverage flags both clears',
    (SELECT count(*) = 2 AND bool_and(status = 'NO_MODELED_CONFLICT') FROM v_qa_unsupported_results));
  DELETE FROM facility_coverage WHERE rating = 'PARTIAL';

  UPDATE rule_facility SET covered = 'NO' WHERE facility_id = 'F1';
  PERFORM pg_temp.expect('a facility ruled out flags both hits',
    (SELECT count(*) = 2 AND bool_and(status = 'IN_MODELED_RESTRICTION') FROM v_qa_unsupported_results));
  UPDATE rule_facility SET covered = 'YES' WHERE facility_id = 'F1';

  -- housing evidence
  INSERT INTO opportunity (property_id, availability, source_url, observed_at, expires_at) VALUES
    ('P_CLEAR', 'AVAILABLE', 'http://example.invalid/a', now(), now() + interval '7 days'),
    ('P_HIT',   'AVAILABLE', 'http://example.invalid/b', now(), now() + interval '7 days'),
    ('P_MIX',   'AVAILABLE', 'http://example.invalid/c', now(), now() + interval '7 days'),
    ('P_NONE',  'AVAILABLE', 'http://example.invalid/d', now() - interval '9 days', now() - interval '1 day');
  PERFORM pg_temp.expect('available clear property is a SCREENED_LEAD',
    (SELECT lead_tier = 'SCREENED_LEAD' FROM v_candidate_opportunities WHERE property_id = 'P_CLEAR'));
  PERFORM pg_temp.expect('available mixed property needs geographic review',
    (SELECT lead_tier = 'NEEDS_GEOGRAPHIC_REVIEW' FROM v_candidate_opportunities WHERE property_id = 'P_MIX'));
  PERFORM pg_temp.expect('property in a modeled restriction is not a candidate',
    NOT EXISTS (SELECT 1 FROM v_candidate_opportunities WHERE property_id = 'P_HIT'));
  PERFORM pg_temp.expect('expired listing counts as UNKNOWN and is not a candidate',
    (SELECT availability = 'UNKNOWN' FROM v_master_inventory WHERE property_id = 'P_NONE')
    AND NOT EXISTS (SELECT 1 FROM v_candidate_opportunities WHERE property_id = 'P_NONE'));

  INSERT INTO policy_evidence (property_id, finding, scope_note, source, observed_at, expires_at)
  VALUES ('P_CLEAR', 'WILL_CONSIDER', 'test', 'test', now(), now() + interval '7 days');
  PERFORM pg_temp.expect('single policy finding is reported',
    (SELECT applicant_acceptance = 'WILL_CONSIDER' FROM v_master_inventory WHERE property_id = 'P_CLEAR'));
  INSERT INTO policy_evidence (property_id, finding, scope_note, source, observed_at, expires_at)
  VALUES ('P_CLEAR', 'RESTRICTED_BY_POLICY', 'test', 'test', now(), now() + interval '7 days');
  PERFORM pg_temp.expect('conflicting policy findings report UNKNOWN',
    (SELECT applicant_acceptance = 'UNKNOWN' FROM v_master_inventory WHERE property_id = 'P_CLEAR'));

  UPDATE screening_rule SET required_categories='{}';
  PERFORM pg_temp.expect('missing categories suppress leads', NOT EXISTS(SELECT FROM v_candidate_opportunities));
  UPDATE screening_rule SET required_categories='{PUBLIC_PARK}';
  UPDATE screening_result SET min_distance_ft=299 WHERE property_id='P_HIT';
  PERFORM pg_temp.expect('fabricated distance is held', (SELECT screening_status='REVIEW_REQUIRED' FROM v_master_inventory WHERE property_id='P_HIT'));
  UPDATE screening_result SET min_distance_ft=300 WHERE property_id='P_HIT';
  DELETE FROM measurement;
  PERFORM pg_temp.expect('missing measurements flag hits',(SELECT count(*)=2 FROM v_qa_unsupported_results));
  INSERT INTO facility_premises VALUES ('F1',3,ST_Multi(ST_MakeEnvelope(21125,0,21225,100,2276)),'OTHER');
  PERFORM pg_temp.expect('uncertainty edge blocks clear even without measurement', NOT EXISTS(SELECT FROM v_candidate_opportunities WHERE property_id='P_CLEAR'));
  DELETE FROM facility_premises WHERE premises_no=3;
  DELETE FROM screening_result WHERE property_id='P_MIX' AND status='IN_MODELED_RESTRICTION';
  PERFORM pg_temp.expect('missing result on linked parcel holds property',(SELECT screening_status='REVIEW_REQUIRED' FROM v_master_inventory WHERE property_id='P_MIX'));
  RAISE NOTICE 'ALL 35 CHECKS PASSED';
END $$;

ROLLBACK;
