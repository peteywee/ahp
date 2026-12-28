-- 2026-12-24. Synthetic input only. No tables, functions or rules installed.
BEGIN READ ONLY;
SET LOCAL statement_timeout = '10s';
DO $checks$
DECLARE
  sample record;
  actual text;
  checked integer := 0;
BEGIN
  FOR sample IN
    SELECT * FROM (VALUES
      -- gap, uncertainty, premise, confirmed use, complete coverage, complete home,
      -- map reviewed, rule confirmed, radius, expected synthetic outcome
      (999,0,true,true,true,true,true,true,1000,'INSIDE'),
      (1000,0,true,true,true,true,true,true,1000,'REVIEW'),
      (1001,0,true,true,true,true,true,true,1000,'OUTSIDE'),
      (999,1,true,true,true,true,true,true,1001,'REVIEW'),
      (1001,1,true,true,true,true,true,true,1001,'REVIEW'),
      (1002,1,true,true,true,true,true,true,1001,'OUTSIDE'),
      (1002,1,true,true,true,true,true,true,1000,'REVIEW'),
      (1002,1,true,true,NULL,true,true,true,1001,'REVIEW'),
      (1002,1,true,true,true,false,true,true,1001,'REVIEW'),
      (1002,1,true,true,true,true,false,true,1001,'REVIEW'),
      (1002,1,true,true,true,true,true,NULL,1001,'REVIEW'),
      (998,1,false,true,true,true,true,true,1001,'REVIEW'),
      (998,1,true,NULL,true,true,true,true,1001,'REVIEW'),
      (998,NULL,true,true,true,true,true,true,1001,'REVIEW'),
      (NULL,0,true,true,true,true,true,true,1001,'REVIEW'),
      (-1,0,true,true,true,true,true,true,1001,'REVIEW'),
      (1002,-1,true,true,true,true,true,true,1001,'REVIEW')
    ) t(gap,err,premises,covered,coverage,footprint,map_ok,rule_ok,radius,expected)
  LOOP
    actual := CASE
      WHEN (sample.gap>=0 AND sample.err>=0 AND sample.premises AND sample.covered
        AND sample.footprint AND sample.map_ok AND sample.rule_ok) IS NOT TRUE THEN 'REVIEW'
      WHEN sample.gap+sample.err<1000 THEN 'INSIDE'
      WHEN sample.coverage AND sample.radius>=1000+sample.err
        AND sample.gap-sample.err>1000 THEN 'OUTSIDE'
      ELSE 'REVIEW' END;
    checked := checked+1;
    IF actual IS DISTINCT FROM sample.expected THEN
      RAISE EXCEPTION 'Failed synthetic decision case %',checked;
    END IF;
  END LOOP;
  IF checked<>17 THEN RAISE EXCEPTION 'Missing case'; END IF;
  RAISE NOTICE 'PASS 17 synthetic evidence checks';
END
$checks$;
ROLLBACK;
