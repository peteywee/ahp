-- AHP candidate 2026-12-23. Run through bin/setup, in a transaction.
CREATE SCHEMA ahp;
SET LOCAL search_path = ahp, public;
CREATE TABLE source_snapshot(
 snapshot_id text PRIMARY KEY, authority text NOT NULL, source_url text NOT NULL,
 retrieved_at timestamptz NOT NULL, row_count bigint NOT NULL CHECK(row_count>=0),
 manifest_sha256 text NOT NULL CHECK(manifest_sha256 ~ '^[a-f0-9]{64}$'));
CREATE TABLE source_row(
 source_row_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 snapshot_id text NOT NULL REFERENCES source_snapshot, object_id bigint NOT NULL,
 attrs jsonb NOT NULL, UNIQUE(snapshot_id,object_id));
CREATE TABLE source_disposition(
 source_row_id bigint PRIMARY KEY REFERENCES source_row,
 disposition text NOT NULL CHECK(disposition IN ('INCLUDED','EXCLUDED','REVIEW_REQUIRED')),
 reason text NOT NULL CHECK(btrim(reason)<>''));
CREATE VIEW v_qa_unreconciled_rows AS
 SELECT s.snapshot_id,count(r.source_row_id)-count(d.source_row_id) AS rows_without_disposition,
 s.row_count-count(r.source_row_id) AS count_gap
 FROM source_snapshot s LEFT JOIN source_row r USING(snapshot_id)
 LEFT JOIN source_disposition d USING(source_row_id)
 GROUP BY s.snapshot_id HAVING s.row_count<>count(r.source_row_id)
 OR count(r.source_row_id)<>count(d.source_row_id);
CREATE TABLE parcel(
 parcel_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 source_row_id bigint UNIQUE NOT NULL REFERENCES source_row, tax_parcel_id text NOT NULL,
 geom geometry(MultiPolygon,2276) NOT NULL CHECK(ST_IsValid(geom) AND NOT ST_IsEmpty(geom)));
CREATE INDEX parcel_geom ON parcel USING gist(geom);
CREATE TABLE property(
 property_id text PRIMARY KEY, property_type text NOT NULL CHECK(property_type IN
 ('HOUSE','APARTMENT_COMPLEX','TOWNHOME','MOBILE_HOME_OR_LOT')),
 main_address text NOT NULL, property_name text, lot_or_space text, park_name text,
 jurisdiction_scope text NOT NULL CHECK(jurisdiction_scope IN
 ('IN_ARLINGTON','OUTSIDE_ENCLAVE','OUTSIDE_EXTERIOR','REVIEW_REQUIRED')),
 location_method text NOT NULL, footprint_complete boolean NOT NULL DEFAULT false,
 UNIQUE(property_id,jurisdiction_scope));
CREATE TABLE property_parcel(
 property_id text REFERENCES property, parcel_id bigint REFERENCES parcel,
 link_method text NOT NULL, confidence text NOT NULL, PRIMARY KEY(property_id,parcel_id));
CREATE TABLE screening_rule(
 rule_id text, rule_version text, citation text NOT NULL, distance_ft float8 NOT NULL
 CHECK(distance_ft>0 AND distance_ft<'Infinity'), measurement_method text NOT NULL,
 text_checked_on date NOT NULL, PRIMARY KEY(rule_id,rule_version));
CREATE TABLE facility(facility_id text PRIMARY KEY, category text NOT NULL, name text NOT NULL);
CREATE TABLE facility_premises(
 facility_id text REFERENCES facility, premises_no int CHECK(premises_no>0),
 geom geometry(MultiPolygon,2276) NOT NULL CHECK(ST_IsValid(geom) AND NOT ST_IsEmpty(geom)),
 geom_source text NOT NULL, PRIMARY KEY(facility_id,premises_no));
CREATE INDEX premises_geom ON facility_premises USING gist(geom);
CREATE TABLE rule_facility(
 rule_id text, rule_version text, facility_id text REFERENCES facility,
 covered text NOT NULL CHECK(covered IN ('YES','NO','UNKNOWN')), evidence text NOT NULL,
 PRIMARY KEY(rule_id,rule_version,facility_id),
 FOREIGN KEY(rule_id,rule_version) REFERENCES screening_rule);
CREATE TABLE facility_coverage(
 rule_id text, rule_version text, category text, source text, as_of date,
 rating text NOT NULL CHECK(rating IN ('COMPLETE_VERIFIED','PARTIAL','UNKNOWN')),
 evidence text NOT NULL, PRIMARY KEY(rule_id,rule_version,category,source,as_of),
 FOREIGN KEY(rule_id,rule_version) REFERENCES screening_rule);
CREATE TABLE screening_run(
 run_id text PRIMARY KEY, rule_id text NOT NULL, rule_version text NOT NULL,
 evaluated_at timestamptz NOT NULL, code_version text NOT NULL,
 uncertainty_ft float8 CHECK(uncertainty_ft>=0 AND uncertainty_ft<'Infinity'),
 search_radius_ft float8 NOT NULL CHECK(search_radius_ft>0 AND search_radius_ft<'Infinity'),
 input_snapshots text[] NOT NULL, is_current boolean NOT NULL DEFAULT false,
 FOREIGN KEY(rule_id,rule_version) REFERENCES screening_rule);
CREATE UNIQUE INDEX one_current_per_rule ON screening_run(rule_id) WHERE is_current;
CREATE TABLE measurement(
 run_id text REFERENCES screening_run, parcel_id bigint REFERENCES parcel,
 facility_id text, premises_no int, distance_ft float8 NOT NULL CHECK(distance_ft>=0 AND distance_ft<'Infinity'),
 PRIMARY KEY(run_id,parcel_id,facility_id,premises_no),
 FOREIGN KEY(facility_id,premises_no) REFERENCES facility_premises);
CREATE TABLE screening_result(
 run_id text REFERENCES screening_run, property_id text, parcel_id bigint,
 status text NOT NULL CHECK(status IN ('IN_MODELED_RESTRICTION','NO_MODELED_CONFLICT','REVIEW_REQUIRED')),
 min_distance_ft float8 CHECK(min_distance_ft>=0 AND min_distance_ft<'Infinity'),
 coverage_complete boolean NOT NULL DEFAULT false, reason_codes text[] NOT NULL DEFAULT '{}',
 scope text GENERATED ALWAYS AS ('IN_ARLINGTON'::text) STORED,
 PRIMARY KEY(run_id,property_id,parcel_id),
 FOREIGN KEY(property_id,parcel_id) REFERENCES property_parcel,
 CONSTRAINT in_scope_only FOREIGN KEY(property_id,scope) REFERENCES property(property_id,jurisdiction_scope),
 CONSTRAINT clear_requires_coverage CHECK(status<>'NO_MODELED_CONFLICT' OR coverage_complete),
 CONSTRAINT hit_requires_distance CHECK(status<>'IN_MODELED_RESTRICTION' OR min_distance_ft IS NOT NULL),
 CONSTRAINT review_requires_reason CHECK(status<>'REVIEW_REQUIRED' OR btrim(array_to_string(reason_codes,','))<>''));
CREATE TABLE opportunity(
 property_id text NOT NULL REFERENCES property, availability text NOT NULL CHECK(availability IN ('AVAILABLE','UNAVAILABLE','UNKNOWN')),
 source_url text NOT NULL, observed_at timestamptz NOT NULL, expires_at timestamptz NOT NULL CHECK(expires_at>observed_at));
CREATE TABLE policy_evidence(
 property_id text NOT NULL REFERENCES property, finding text NOT NULL CHECK(finding IN ('WILL_CONSIDER','RESTRICTED_BY_POLICY','UNKNOWN')),
 scope_note text NOT NULL, source text NOT NULL, observed_at timestamptz NOT NULL,
 expires_at timestamptz NOT NULL CHECK(expires_at>observed_at));
