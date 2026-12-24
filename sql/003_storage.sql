-- 2026-12-24 | One-time migration, inside a transaction, before source import.
CREATE SCHEMA ahp_store;
REVOKE ALL ON SCHEMA ahp_store FROM PUBLIC;
SET LOCAL search_path=ahp_store,ahp,public;
CREATE TABLE revision (
 id integer PRIMARY KEY CHECK(id=3), migration_sha256 text NOT NULL
 CHECK(migration_sha256 ~ '^[0-9a-f]{64}$'), applied_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE ahp.source_snapshot ALTER COLUMN retrieved_at DROP NOT NULL,
 ADD COLUMN ingested_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 ADD COLUMN acquisition_note text,
 ADD CONSTRAINT explain_missing_time CHECK(retrieved_at IS NOT NULL OR
   nullif(btrim(acquisition_note),'') IS NOT NULL);
CREATE TABLE source_ledger (
 source_row_id bigint PRIMARY KEY REFERENCES ahp.source_disposition,
 source_kind text NOT NULL CHECK(source_kind IN ('city_parcel','city_community')),
 original jsonb NOT NULL CHECK(jsonb_typeof(original)='object' AND original ?& ARRAY['source_id','disposition']),
 UNIQUE(source_row_id,source_kind)
);
CREATE TABLE housing (
 property_id text PRIMARY KEY REFERENCES ahp.property,
 original jsonb NOT NULL CHECK(jsonb_typeof(original)='object' AND
 (original->>'property_id'=property_id AND original->>'screening_status'='NOT_SCREENED') IS TRUE)
);
CREATE TABLE review (
 source_row_id bigint PRIMARY KEY REFERENCES source_ledger,
 candidate_id text NOT NULL UNIQUE, reason text NOT NULL CHECK(btrim(reason)<>''),
 original jsonb NOT NULL CHECK((original->>'property_id'=candidate_id AND original->>'review_reason'=reason) IS TRUE),
 status text NOT NULL DEFAULT 'OPEN' CHECK(status IN ('OPEN','RESOLVED')),
 resolved_at timestamptz, resolution text,
 CHECK((status='OPEN' AND resolved_at IS NULL AND resolution IS NULL) OR
       (status='RESOLVED' AND resolved_at IS NOT NULL AND nullif(btrim(resolution),'') IS NOT NULL))
);
CREATE TABLE geometry_quarantine (
 source_row_id bigint PRIMARY KEY REFERENCES source_ledger,
 reason text NOT NULL CHECK(btrim(reason)<>''), source_srid integer NOT NULL CHECK(source_srid=4326),
 original_geometry jsonb NOT NULL, recorded_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE community_link (
 community_row_id bigint, parcel_row_id bigint,
 community_kind text GENERATED ALWAYS AS ('city_community'::text) STORED,
 parcel_kind text GENERATED ALWAYS AS ('city_parcel'::text) STORED,
 original jsonb NOT NULL CHECK(jsonb_typeof(original)='object' AND
 original ?& ARRAY['community_source_id','parcel_source_id','match_methods']),
 PRIMARY KEY(community_row_id,parcel_row_id),
 FOREIGN KEY(community_row_id,community_kind) REFERENCES source_ledger(source_row_id,source_kind),
 FOREIGN KEY(parcel_row_id,parcel_kind) REFERENCES source_ledger(source_row_id,source_kind)
);
CREATE INDEX link_by_parcel ON community_link(parcel_row_id);
CREATE TABLE facility_point (
 source_row_id bigint PRIMARY KEY REFERENCES ahp.source_row,
 facility_id text NOT NULL UNIQUE REFERENCES ahp.facility,
 point geometry(Point,4326) NOT NULL CHECK(NOT ST_IsEmpty(point) AND
 ST_X(point) BETWEEN -180 AND 180 AND ST_Y(point) BETWEEN -90 AND 90)
);
CREATE INDEX point_location ON facility_point USING gist(point);
