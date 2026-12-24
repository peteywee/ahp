-- This file belongs to the isolated rehearsal only.
-- phase source identity
INSERT INTO source_row(snapshot_id,object_id,attrs) SELECT kind,oid,doc FROM stage.raw;
ANALYZE source_row;
SELECT stage.guard(count(*)=220093 AND bool_and(s.attrs=r.doc),'source round trip')
FROM source_row s JOIN stage.raw r ON (s.snapshot_id,s.object_id)=(r.kind,r.oid);
ALTER TABLE stage.ledger ADD PRIMARY KEY(source,source_id);
ALTER TABLE stage.inventory ADD PRIMARY KEY(property_id);
ALTER TABLE stage.review ADD PRIMARY KEY(property_id);
ALTER TABLE stage.links ADD PRIMARY KEY(community_source_id,parcel_source_id);
CREATE TABLE stage.ident AS
 SELECT s.source_row_id AS sid,s.snapshot_id AS kind,s.object_id AS oid,
 s.attrs->'attributes'->>'TaxParcelId' AS tax FROM source_row s;
ALTER TABLE stage.ident ADD PRIMARY KEY(kind,oid);
CREATE UNIQUE INDEX tax_keys ON stage.ident(kind,tax);
ANALYZE stage.ident;
SELECT stage.guard(count(*)=109660,'tax keys') FROM stage.ident p JOIN stage.ident l USING(tax)
 WHERE p.kind='parcels' AND l.kind='landuse';
-- phase geometry decode
CREATE FUNCTION stage.decode_shape(w text) RETURNS geometry LANGUAGE plpgsql STRICT AS $$
BEGIN
 RETURN ST_GeomFromWKB(decode(w,'hex'),4326);
EXCEPTION WHEN OTHERS THEN
 IF SQLERRM='Polygon must have at least four points in each ring' THEN RETURN NULL; END IF;
 RAISE;
END $$;
CREATE TABLE stage.shape AS SELECT oid,stage.decode_shape(wkb) AS g
 FROM stage.raw WHERE kind='parcels';
ALTER TABLE stage.shape ADD PRIMARY KEY(oid);
ALTER TABLE stage.shape ADD COLUMN valid boolean;
UPDATE stage.shape SET valid=coalesce(NOT ST_IsEmpty(g) AND ST_IsValid(g,0)
 AND GeometryType(g) IN ('POLYGON','MULTIPOLYGON'),false);
ANALYZE stage.shape;
SELECT stage.guard(count(*)=109660 AND bool_and(valid=(jurisdiction_status<>'GEOMETRY_REVIEW')),'geometry disposition')
FROM stage.shape JOIN stage.ledger ON oid=source_id::bigint AND source='city_parcel';
-- phase scope check
CREATE TABLE stage.scopes AS
 SELECT oid,CASE WHEN NOT valid THEN 'GEOMETRY_REVIEW'
 WHEN ST_Contains(c.geom,g) THEN 'IN_SCOPE'
 WHEN ST_Intersects(c.geom,g) THEN 'BOUNDARY_REVIEW' ELSE 'OUT_OF_SCOPE' END AS scope
 FROM stage.shape CROSS JOIN (SELECT ST_GeomFromGeoJSON(doc) AS geom FROM stage.city OFFSET 0) c;
SELECT stage.guard(count(*)=109660 AND bool_and(scope=jurisdiction_status),'parcel jurisdiction')
 FROM stage.scopes JOIN stage.ledger ON oid=source_id::bigint AND source='city_parcel';
-- phase projected parcels
INSERT INTO parcel(source_row_id,tax_parcel_id,geom)
 SELECT i.sid,i.tax,ST_Multi(ST_Transform(s.g,2276)) FROM stage.shape s JOIN stage.ident i USING(oid)
 WHERE i.kind='parcels' AND s.valid;
ANALYZE parcel;
-- phase source crosswalk
CREATE TABLE stage.quarantine AS
 SELECT s.oid,CASE WHEN r.wkb IS NULL THEN 'missing'
 WHEN g IS NULL THEN 'short_ring' ELSE ST_IsValidReason(g) END AS reason
 FROM stage.shape s JOIN stage.raw r USING(oid) WHERE r.kind='parcels' AND NOT valid;
SELECT stage.guard(count(*)=61 AND count(*) FILTER (WHERE reason='short_ring')=4,'geometry quarantine')
 FROM stage.quarantine;
SELECT stage.guard(count(*)=109599 AND bool_and(ST_SRID(p.geom)=2276 AND
 ST_IsValid(p.geom,0) AND ST_Equals(p.geom,ST_Multi(ST_Transform(s.g,2276)))),'projected geometries')
 FROM parcel p JOIN stage.ident i ON i.sid=p.source_row_id AND i.kind='parcels' AND p.tax_parcel_id=i.tax
 JOIN stage.shape s ON s.oid=i.oid AND s.valid;
CREATE TABLE stage.map AS
 SELECT l.*,i.sid,land.sid AS land_sid,land.oid AS land_oid,
 CASE WHEN disposition LIKE 'INVENTORY%' OR disposition='LINKED_TO_COMMUNITY' THEN 'INCLUDED'
      WHEN disposition='REVIEW_REQUIRED' THEN 'REVIEW_REQUIRED'
      WHEN disposition IN ('NONRESIDENTIAL_OR_VACANT_SOURCE_USE','OUTSIDE_PROJECT') THEN 'EXCLUDED' END AS action
 FROM stage.ledger l JOIN stage.ident i ON l.source_id::bigint=i.oid AND
 ((i.kind='parcels' AND l.source='city_parcel' AND l.parcel_id=i.tax)
 OR (i.kind='community' AND l.source='city_community'))
 LEFT JOIN stage.ident land ON land.kind='landuse' AND land.tax=i.tax;
ALTER TABLE stage.map ADD PRIMARY KEY(sid);
CREATE UNIQUE INDEX map_source ON stage.map(source,source_id);
ANALYZE stage.map;
SELECT stage.guard(count(*)=110006 AND count(land_sid)=109660 AND count(action)=110006
 AND count(*) FILTER(WHERE action='EXCLUDED')=8635
 AND count(*) FILTER(WHERE action='REVIEW_REQUIRED')=2516,'ledger mapping') FROM stage.map;
SELECT stage.guard(count(*)=346 AND bool_and(
 CASE WHEN ST_Contains(ST_GeomFromGeoJSON(c.doc),ST_GeomFromText(
 'POINT('||(r.doc#>>'{geometry,x}')||' '||(r.doc#>>'{geometry,y}')||')',4326))
 THEN m.jurisdiction_status='IN_SCOPE' ELSE m.jurisdiction_status='OUT_OF_SCOPE' END
 AND coalesce(m.output_property_id='arlington-community:'||(r.doc#>>'{attributes,GlobalID}'),m.action='EXCLUDED')),
 'community boundaries and IDs') FROM stage.raw r JOIN stage.map m ON r.oid=m.source_id::bigint
 AND m.source='city_community' CROSS JOIN stage.city c WHERE r.kind='community';
SELECT stage.guard(count(*)=349,'community link endpoints') FROM stage.links l
 JOIN stage.map p ON p.source='city_parcel' AND p.source_id=l.parcel_source_id
 AND p.parcel_id=l.parcel_id AND p.jurisdiction_status=l.parcel_jurisdiction_status
 JOIN stage.map c ON c.source='city_community' AND c.source_id=l.community_source_id
 JOIN source_row r ON r.source_row_id=c.sid
 AND l.community_id='arlington-community:'||(r.attrs#>>'{attributes,GlobalID}')
 AND (c.output_property_id=l.community_id OR (c.disposition='OUTSIDE_PROJECT' AND c.output_property_id IS NULL));
-- phase source dispositions
INSERT INTO source_disposition
 SELECT sid,action,coalesce(review_reason,disposition) FROM stage.map
 UNION ALL SELECT land_sid,action,'TaxParcelId match: '||coalesce(review_reason,disposition)
 FROM stage.map WHERE land_sid IS NOT NULL
 UNION ALL SELECT sid,'REVIEW_REQUIRED','Historical point only, unverified premises'
 FROM stage.ident WHERE kind='facility';
SELECT stage.guard(NOT EXISTS(SELECT FROM v_qa_unreconciled_rows),'undisposed source rows');
INSERT INTO facility
 SELECT 'v06-point-'||oid,doc->>'type',doc->>'name' FROM stage.raw WHERE kind='facility';
SELECT stage.guard(count(*)=427 AND count(*) FILTER(WHERE category='school')=101 AND
 count(*) FILTER(WHERE category='daycare')=194 AND count(*) FILTER(WHERE category='park')=132
 AND bool_and((doc->>'lat')::float8 BETWEEN -90 AND 90 AND (doc->>'lng')::float8 BETWEEN -180 AND 180),
 'facility identity') FROM facility JOIN stage.raw ON kind='facility' AND facility_id='v06-point-'||oid
 AND name=doc->>'name' AND category=doc->>'type';
-- phase housing
SELECT stage.guard(count(*)=2516 AND count(DISTINCT property_id)=2516 AND bool_and(
 r.screening_status='NOT_SCREENED' AND r.review_reason=m.review_reason AND r.jurisdiction_status=m.jurisdiction_status),
 'review queue') FROM stage.review r JOIN stage.map m ON r.property_id=m.output_property_id
 AND m.action='REVIEW_REQUIRED';
SELECT stage.guard(NOT EXISTS(SELECT FROM stage.inventory JOIN stage.review USING(property_id)),
 'inventory overlaps review');
INSERT INTO property(property_id,property_type,main_address,property_name,lot_or_space,park_name,
 jurisdiction_scope,location_method,footprint_complete)
 SELECT property_id,CASE property_type WHEN 'single_family_residential' THEN 'HOUSE'
 WHEN 'apartment_complex' THEN 'APARTMENT_COMPLEX' END,street_address,property_name,lot_or_space,
 park_name,'IN_ARLINGTON',scope_basis,false FROM stage.inventory
 WHERE jurisdiction_status='IN_SCOPE' AND screening_status='NOT_SCREENED' AND availability_status='UNKNOWN'
 AND applicant_acceptance_status='UNKNOWN' AND review_reason IS NULL;
ANALYZE property;
CREATE TABLE stage.accepted AS
 SELECT m.sid,m.source,m.source_id,m.output_property_id AS property_id,m.land_oid,m.parcel_id,m.disposition
 FROM stage.map m JOIN property p ON p.property_id=m.output_property_id
 WHERE action='INCLUDED' AND jurisdiction_status='IN_SCOPE';
SELECT stage.guard(count(*)=98855 AND count(DISTINCT property_id)=98601,'accepted source links') FROM stage.accepted;
SELECT stage.guard(count(*)=254,'accepted community links') FROM stage.accepted a JOIN stage.links l ON
 a.source='city_parcel' AND l.parcel_source_id=a.source_id AND l.community_id=a.property_id
 AND a.disposition='LINKED_TO_COMMUNITY';
INSERT INTO property_parcel
 SELECT a.property_id,p.parcel_id,a.disposition,'CANDIDATE'
 FROM stage.accepted a JOIN parcel p ON a.sid=p.source_row_id
 JOIN stage.inventory i ON a.property_id=i.property_id
 WHERE a.source='city_parcel' AND a.parcel_id=ANY(string_to_array(i.parcel_ids,';'))
 AND ('parcel:'||a.source_id)=ANY(string_to_array(i.source_record_ids,';'))
 AND ('landuse:'||a.land_oid)=ANY(string_to_array(i.source_record_ids,';'));
SELECT stage.guard(count(*)=98603 AND count(DISTINCT property_id)=98601,'property parcel coverage')
 FROM property_parcel;
SELECT stage.guard(count(*)=98601 AND count(*) FILTER(WHERE property_type='HOUSE')=98349
 AND count(*) FILTER(WHERE property_type='APARTMENT_COMPLEX')=252
 AND bool_and(NOT footprint_complete),'inventory totals') FROM property;
-- phase verify
SELECT stage.guard(count(*)=2516,'review source ids')
 FROM stage.map m JOIN stage.review r ON r.property_id=m.output_property_id
 WHERE CASE WHEN m.source='city_parcel' THEN
 ('parcel:'||m.source_id)=any(string_to_array(r.source_record_ids,';'))
 AND ('landuse:'||m.land_oid)=any(string_to_array(r.source_record_ids,';'))
 ELSE r.source_record_ids LIKE ('community:'||m.source_id||':%') END;
SELECT stage.guard(count(*)=252,'community property identity') FROM stage.inventory i
 JOIN stage.accepted a USING(property_id) WHERE a.source='city_community'
 AND i.source_record_ids LIKE ('community:'||a.source_id||':%');
SELECT stage.guard(count(*)=98601,'property field parity') FROM property p JOIN stage.inventory i USING(property_id)
 WHERE p.main_address=i.street_address AND p.property_name IS NOT DISTINCT FROM i.property_name
 AND p.location_method=i.scope_basis AND p.lot_or_space IS NOT DISTINCT FROM i.lot_or_space
 AND p.park_name IS NOT DISTINCT FROM i.park_name;
SELECT stage.guard(count(*)=59,'quarantine housing overlap')
 FROM stage.quarantine q JOIN stage.map m ON m.source='city_parcel' AND m.source_id=q.oid::text
 WHERE m.action='REVIEW_REQUIRED';
SELECT stage.guard(NOT EXISTS(SELECT FROM facility_premises) AND NOT EXISTS(SELECT FROM screening_run)
 AND NOT EXISTS(SELECT FROM screening_result) AND NOT EXISTS(SELECT FROM measurement)
 AND NOT EXISTS(SELECT FROM opportunity) AND NOT EXISTS(SELECT FROM policy_evidence)
 AND NOT EXISTS(SELECT FROM screening_rule),'unexpected screening or opportunity data');
-- phase rollback controls
DO $$
BEGIN
 BEGIN
  DELETE FROM source_disposition WHERE source_row_id=(SELECT min(source_row_id) FROM source_row);
  IF NOT EXISTS(SELECT FROM v_qa_unreconciled_rows WHERE rows_without_disposition=1)
   THEN RAISE EXCEPTION 'Missing disposition was not detected'; END IF;
  RAISE EXCEPTION USING ERRCODE='Z0001',MESSAGE='rollback deletion';
 EXCEPTION WHEN SQLSTATE 'Z0001' THEN NULL;
 END;
 PERFORM stage.guard(NOT EXISTS(SELECT FROM v_qa_unreconciled_rows),'rollback failed');
 BEGIN
  INSERT INTO source_row(snapshot_id,object_id,attrs) SELECT snapshot_id,object_id,attrs FROM source_row LIMIT 1;
  RAISE EXCEPTION 'Duplicate accepted';
 EXCEPTION WHEN unique_violation THEN NULL;
 END;
 BEGIN
  INSERT INTO parcel(source_row_id,tax_parcel_id,geom)
   SELECT i.sid,i.tax,ST_Multi(ST_MakeEnvelope(0,0,1,1,4326))
   FROM stage.quarantine q JOIN stage.ident i USING(oid) WHERE i.kind='parcels' LIMIT 1;
  RAISE EXCEPTION 'Bad CRS accepted';
 EXCEPTION WHEN SQLSTATE '22023' THEN IF position('Geometry SRID' in SQLERRM)=0 THEN RAISE; END IF;
 END;
END $$;
-- phase report
DO $$
DECLARE result json;
BEGIN
 SELECT json_build_object(
 'postgres',current_setting('server_version'),'postgis',postgis_lib_version(),
 'source_rows',(SELECT count(*) FROM source_row),
 'dispositions',(SELECT count(*) FROM source_disposition),
 'ledger_gaps',(SELECT count(*) FROM v_qa_unreconciled_rows),
 'by_source',(SELECT json_object_agg(snapshot_id,totals) FROM (
 SELECT snapshot_id,json_object_agg(disposition,n) totals FROM (
 SELECT snapshot_id,disposition,count(*) n FROM source_row JOIN source_disposition USING(source_row_id)
 GROUP BY 1,2) counts GROUP BY 1) grouped),
 'projected_parcels',(SELECT count(*) FROM parcel),
 'quarantined',(SELECT count(*) FROM stage.quarantine),
 'short_rings',(SELECT count(*) FROM stage.quarantine WHERE reason='short_ring'),
 'inventory',(SELECT count(*) FROM property),
 'review',(SELECT count(*) FROM stage.review),
 'property_links',(SELECT count(*) FROM property_parcel),
 'community_links',(SELECT json_object_agg(disposition,n) FROM (
 SELECT m.disposition,count(*) n FROM stage.links l JOIN stage.map m
 ON m.source='city_community' AND m.source_id=l.community_source_id GROUP BY 1) counts),
 'facility_points',(SELECT count(*) FROM facility),
 'screening_results',(SELECT count(*) FROM screening_result),
 'negative_controls',json_build_array('missing_disposition_rollback','duplicate_source_id','wrong_srid')
 ) INTO result;
 RAISE NOTICE 'REPORT %',result;
END $$;
