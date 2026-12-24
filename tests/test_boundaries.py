"""Synthetic boundary audit controls. No network or GIS source files."""
import json
import runpy
import tempfile
import unittest
from pathlib import Path

a=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/boundary-review'))
b=a['b']

class Boundaries(unittest.TestCase):
    def test_no_shared_or_ambiguous_promotions(self):
        h=['11','IN_SCOPE','Institutional','INTERIOR']
        check=a['agreement']
        self.assertEqual(check([h],['11']),'SAME_PARCEL_LEAD')
        self.assertEqual(check([h],['12']),'CONFLICT')
        for hits,addr in [([],[]),([h,h],['11']),([h],['11','12'])]:
            self.assertEqual(check(hits,addr),'MISSING_OR_MULTIPLE')
        for item in [['11','OUT_OF_SCOPE','','INTERIOR'],['11','IN_SCOPE','','EDGE']]:
            self.assertEqual(check([item],['11']),'SCOPE_OR_EDGE')

    def test_duplicate_park(self):
        entry={'properties':{'CartegraphID':'p'}}
        with self.assertRaisesRegex(ValueError,'duplicate'):
            a['keyed']([entry,entry])

    def test_invalid_identifier(self):
        for bad in [None,True,'10',-1]:
            with self.assertRaisesRegex(ValueError,'Invalid source ID'):
                b['check_ids']([{'id':bad,'properties':{'id':bad}}],[bad],'id')

    def test_wrong_crs(self):
        with tempfile.TemporaryDirectory() as root:
            d=Path(root)
            (d/'city8').write_text(json.dumps(dict(type='FeatureCollection',crs={'properties':{'name':'EPSG:2276'}})))
            (d/'city8ids').write_text('{}')
            with self.assertRaisesRegex(ValueError,'CRS'):
                b['layer'](d,'city8')

    def test_duplicate_operation_number(self):
        with tempfile.TemporaryDirectory() as root:
            d=Path(root)
            (d/'care').write_text(json.dumps([dict(operation_id=str(i),operation_number='1') for i in (1,2)]))
            (d/'count').write_text('[{"count":"2"}]')
            with self.assertRaisesRegex(ValueError,'operation number'):
                b['childcare'](d)

    def test_shape_disagreement(self):
        with tempfile.TemporaryDirectory() as root:
            d=Path(root)
            f=dict(id=1,properties=dict(OBJECTID=1,CartegraphID='P',Name1='Example'),geometry={'coordinates':[[1,1]]})
            obj=dict(type='FeatureCollection',features=[f])
            (d/'parks').write_text(json.dumps(obj))
            for k in a['routes']:
                (d/(k+'.ids')).write_text('{"objectIds":[1]}')
                (d/(k+'.data')).write_text(json.dumps(obj))
            f['geometry']['coordinates']=[[2,2]]
            (d/'open.data').write_text(json.dumps(obj))
            with self.assertRaisesRegex(ValueError,'outline disagreement'):
                a['park_check'](d,d)
