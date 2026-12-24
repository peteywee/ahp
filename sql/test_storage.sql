-- 2026-12-24. Synthetic only, executed on restored clones.
BEGIN;
SET LOCAL search_path=ahp_store,ahp,public;
DO $$
DECLARE sid bigint; other bigint;
BEGIN
 BEGIN
  INSERT INTO source_snapshot(snapshot_id,authority,source_url,row_count,manifest_sha256)
  VALUES ('bad','fixture','urn:test',0,repeat('0',64));
  RAISE EXCEPTION 'Unknown collection time requires a note';
 EXCEPTION WHEN check_violation THEN
  IF position('explain_missing_time' in SQLERRM)=0 THEN RAISE; END IF;
 END;
 INSERT INTO source_snapshot(snapshot_id,authority,source_url,row_count,manifest_sha256,acquisition_note)
 VALUES ('fixture','fixture','urn:test',2,repeat('0',64),'Time unknown');
 IF NOT EXISTS(SELECT FROM source_snapshot WHERE snapshot_id='fixture' AND retrieved_at IS NULL
 AND ingested_at IS NOT NULL) THEN RAISE EXCEPTION 'Missing time semantics'; END IF;
 INSERT INTO source_row(snapshot_id,object_id,attrs) VALUES ('fixture',1,'{}') RETURNING source_row_id INTO sid;
 INSERT INTO source_row(snapshot_id,object_id,attrs) VALUES ('fixture',2,'{}') RETURNING source_row_id INTO other;
 INSERT INTO source_disposition VALUES (sid,'REVIEW_REQUIRED','test'),(other,'EXCLUDED','outside');
 INSERT INTO source_ledger VALUES (sid,'city_parcel','{"source_id":"1","disposition":"REVIEW_REQUIRED"}'),
 (other,'city_community','{"source_id":"2","disposition":"OUTSIDE_PROJECT"}');
 INSERT INTO review(source_row_id,candidate_id,reason,original)
 VALUES(sid,'p','invalid','{"property_id":"p","review_reason":"invalid"}');
 BEGIN
  UPDATE review SET status='RESOLVED' WHERE source_row_id=sid;
  RAISE EXCEPTION 'Resolution without evidence accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
 INSERT INTO community_link(community_row_id,parcel_row_id,original) VALUES
 (other,sid,'{"community_source_id":"2","parcel_source_id":"1","match_methods":"test"}');
 BEGIN
  INSERT INTO community_link(community_row_id,parcel_row_id,original) VALUES
  (sid,other,'{"community_source_id":"1","parcel_source_id":"2","match_methods":"test"}');
  RAISE EXCEPTION 'Reversed link accepted';
 EXCEPTION WHEN foreign_key_violation THEN NULL;
 END;
 BEGIN
  INSERT INTO geometry_quarantine(source_row_id,reason,source_srid,original_geometry)
  VALUES(sid,'bad ring',2276,'{}');
  RAISE EXCEPTION 'Wrong raw CRS accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;
 IF EXISTS(SELECT FROM v_qa_unreconciled_rows) THEN RAISE EXCEPTION 'Ledger gap'; END IF;
 RAISE NOTICE 'STORAGE TESTS PASSED';
END $$;
ROLLBACK;
