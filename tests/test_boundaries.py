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

    def test_street_key_preserves_units_direction_number(self):
        key=a['street_key']
        self.assertEqual(key(' 12 main blv '),key('12 MAIN BLVD'))
        self.assertEqual(key('12 MAIN PWY'),key('12 MAIN PKWY'))
        self.assertEqual(key('12 MAIN PLC'),key('12 MAIN PL'))
        for x in ['12 E MAIN BLVD','12 MAIN BLVD STE 2','13 MAIN BLVD','12 MAIN']:
            self.assertNotEqual(key(x),key('12 MAIN BLV'))

    def test_no_point_is_not_a_conflict(self):
        result=a['point_result']
        self.assertEqual(result(None,['42']),'NO_LINK')
        self.assertEqual(result([],['42']),'NO_BASE_HIT')
        h=[['42','IN_SCOPE','Other','INTERIOR']]
        self.assertEqual(result(h,['43']),'CONFLICT')
        self.assertEqual(result(h,['42','43']),'MISSING_OR_MULTIPLE')

    def test_acreage_is_only_a_diagnostic(self):
        g=a['ogr'].CreateGeometryFromWkt('POLYGON ((0 0, 330 0, 330 132, 0 132, 0 0))')
        check=a['area_check']
        self.assertTrue(check(g,1)['within_half_tenth'])
        self.assertFalse(check(g,1.1)['within_half_tenth'])
        for v in [0,None,True,float('nan')]:
            with self.assertRaises(ValueError):
                check(g,v)

    def test_mutual_overlap_rejects_partial_or_touch(self):
        def rect(width,start=0):
            return a['ogr'].CreateGeometryFromWkt(
                f'POLYGON (({start} 0,{width} 0,{width} 1,{start} 1,{start} 0))')
        self.assertIsNone(a['overlap'](rect(1),rect(2,1)))
        self.assertFalse(a['overlap'](rect(1),rect(2))[2])
        self.assertFalse(a['overlap'](rect(2),rect(1))[2])
        self.assertTrue(a['overlap'](rect(1),rect(1))[2])

    def test_issuance_link_requires_identity_and_status(self):
        row=dict(operation_id='1',operation_type='Licensed Center',operation_number='001',
                 operation_status='Y',temporarily_closed='NO',type_of_issuance='Full Permit',
                 issuance_date='2020-01-01',conditions_on_permit='YES')
        check=a['license_index']
        self.assertEqual(check([row],[row]),{'1':row})
        for bad in [[],[row,row],[dict(row,operation_number='1')],[dict(row,operation_status='N')],
                    [dict(row,conditions_on_permit='')],[dict(row,operation_id='2')]]:
            with self.assertRaises(ValueError):
                check([row],bad)

    def test_state_point_outlier_not_moved(self):
        targets={}
        row=dict(city='Arlington',operation_id='1')
        geo=dict(latitude='0',longitude='0')
        a['add_points'](dict(uses={},licenses={'1':dict(location_address_geo=geo)}),targets,[row])
        self.assertFalse(targets)
        self.assertEqual(geo,dict(latitude='0',longitude='0'))
