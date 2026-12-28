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
    -- A hole, shared edge and multiple properties must not be treated as simple interiors.
    site := ST_Difference(home,ST_MakeEnvelope(30,30,70,70,2276));
    IF ST_Intersects(site,ST_Point(50,50,2276)) OR
       NOT ST_Touches(site,ST_Point(30,50,2276)) OR
       NOT ST_Contains(site,ST_Point(20,20,2276)) OR
       NOT ST_Touches(home,ST_MakeEnvelope(100,0,200,100,2276)) OR
       NOT ST_Overlaps(home,ST_MakeEnvelope(90,0,200,100,2276)) OR
       ST_Intersects(home,ST_Point(100.001,50,2276)) OR
       ST_Contains(home,ST_Point(100,50,2276)) THEN
        RAISE EXCEPTION 'Edge, overlap or hole fixture failed';
    END IF;
    RAISE NOTICE 'PASS 7 separations, containment and 7 topology checks';
END
$test$;
ROLLBACK;
