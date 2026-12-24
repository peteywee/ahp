-- Synthetic only. No application tables. 2026-12-24
BEGIN READ ONLY;
SET LOCAL statement_timeout = '10s';
SET LOCAL search_path = pg_catalog, public;
DO $test$
DECLARE
    home geometry := ST_MakeEnvelope(0,0,100,100,2276);
    site geometry;
    gap float8;
    uncertainty float8 := 2; -- Synthetic input only, never a prescribed tolerance.
    label text;
    item record;
BEGIN
    FOR item IN SELECT * FROM (VALUES
        (997,'INSIDE'),(998,'REVIEW'),(999,'REVIEW'),(1000,'REVIEW'),
        (1001,'REVIEW'),(1002,'REVIEW'),(1003,'OUTSIDE')
    ) cases(offset_ft,expected) LOOP
        site := ST_MakeEnvelope(100+item.offset_ft,0,300+item.offset_ft,100,2276);
        gap := ST_Distance(ST_Boundary(home),ST_Boundary(site));
        label := CASE WHEN gap+uncertainty<1000 THEN 'INSIDE'
                      WHEN gap-uncertainty>1000 THEN 'OUTSIDE' ELSE 'REVIEW' END;
        IF gap IS NULL OR abs(gap-item.offset_ft)>1e-8 OR label IS DISTINCT FROM item.expected
           OR ST_DWithin(home,site,1000) IS DISTINCT FROM (item.offset_ft<=1000)
           OR ST_Distance(ST_Centroid(home),ST_Centroid(site))<=1000 THEN
            RAISE EXCEPTION 'Unexpected geometry result at %',item.offset_ft;
        END IF;
    END LOOP;
    -- Containment exposes the difference between filled polygons and their lines.
    site := ST_MakeEnvelope(10,10,20,20,2276);
    IF ST_Disjoint(home,site) OR ST_Distance(home,site)<>0 OR
       ST_Distance(ST_Boundary(home),ST_Boundary(site))<>10 THEN
        RAISE EXCEPTION 'Containment fixture failed';
    END IF;
    RAISE NOTICE 'PASS 7 separation cases and 1 containment case';
END
$test$;
ROLLBACK;
