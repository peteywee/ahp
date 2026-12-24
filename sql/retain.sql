-- Disposable staging adapter. Each section is a separate transactional checkpoint.
-- phase evidence
INSERT INTO ahp_store.source_ledger(source_row_id,source_kind,original)
 SELECT m.sid,l.source,to_jsonb(l) FROM stage.ledger l JOIN stage.map m USING(source,source_id);
INSERT INTO ahp_store.review(source_row_id,candidate_id,reason,original)
 SELECT m.sid,r.property_id,r.review_reason,to_jsonb(r) FROM stage.review r
 JOIN stage.map m ON m.output_property_id=r.property_id AND m.action='REVIEW_REQUIRED';
INSERT INTO ahp_store.geometry_quarantine
 (source_row_id,reason,source_srid,original_geometry)
 SELECT i.sid,q.reason,4326,s.attrs->'geometry' FROM stage.quarantine q
 JOIN stage.ident i ON q.oid=i.oid AND i.kind='parcels' JOIN ahp.source_row s ON s.source_row_id=i.sid;
INSERT INTO ahp_store.community_link(community_row_id,parcel_row_id,original)
 SELECT c.sid,p.sid,to_jsonb(l) FROM stage.links l
 JOIN stage.map p ON p.source='city_parcel' AND p.source_id=l.parcel_source_id
 JOIN stage.map c ON c.source='city_community' AND c.source_id=l.community_source_id;
INSERT INTO ahp_store.facility_point(source_row_id,facility_id,point)
 SELECT source_row_id,'v06-point-'||object_id,ST_SetSRID(ST_MakePoint(
 (attrs->>'lng')::float8,(attrs->>'lat')::float8),4326)
 FROM ahp.source_row WHERE snapshot_id='facility';
-- phase inventory
INSERT INTO ahp_store.housing SELECT property_id,to_jsonb(i) FROM stage.inventory i;
-- phase parity
SELECT stage.guard(count(*)=98601,'inventory retention') FROM ahp_store.housing h
 JOIN stage.inventory i USING(property_id) WHERE h.original=to_jsonb(i);
SELECT stage.guard(count(*)=110006,'ledger retention') FROM ahp_store.source_ledger l
 JOIN stage.map m ON l.source_row_id=m.sid JOIN stage.ledger d USING(source,source_id)
 WHERE to_jsonb(d)=l.original;
SELECT stage.guard(count(*)=2516,'review retention') FROM ahp_store.review r
 JOIN stage.review d ON r.candidate_id=d.property_id WHERE to_jsonb(d)=r.original;
SELECT stage.guard(count(*)=349,'link retention') FROM ahp_store.community_link l
 JOIN stage.map p ON p.sid=l.parcel_row_id JOIN stage.map c ON c.sid=l.community_row_id
 JOIN stage.links d ON d.community_source_id=c.source_id AND d.parcel_source_id=p.source_id
 WHERE to_jsonb(d)=l.original;
SELECT stage.guard(count(*)=61,'quarantine retention') FROM ahp_store.geometry_quarantine q
 JOIN ahp.source_row s USING(source_row_id) WHERE q.original_geometry=s.attrs->'geometry'
 AND NOT EXISTS(SELECT FROM ahp.parcel p WHERE p.source_row_id=q.source_row_id);
SELECT stage.guard(count(*)=427,'point retention') FROM ahp_store.facility_point f
 JOIN ahp.source_row s USING(source_row_id) WHERE ST_X(f.point)=(s.attrs->>'lng')::float8
 AND ST_Y(f.point)=(s.attrs->>'lat')::float8;
