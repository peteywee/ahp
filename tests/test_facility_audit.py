"""2026-12-24. Synthetic data only. No connections."""
from pathlib import Path
import runpy
import unittest

a=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/audit-facilities'))

class FacilityAudit(unittest.TestCase):
    def test_address_evidence(self):
        lead=['101','IN_SCOPE',True]
        base=['101','1',True,'IN_SCOPE']
        check=a['address_check']
        self.assertEqual(check([base],[]),'NO_ADDRESS_MATCH')
        self.assertEqual(check([],[lead]),'ADDRESS_ONLY')
        self.assertEqual(check([base],[lead]),'AGREES')
        self.assertEqual(check([base],[lead,lead]),'MULTIPLE_ADDRESS_MATCHES')
        self.assertEqual(check([base],[['102','IN_SCOPE',True]]),'CONFLICT_OR_AMBIGUOUS')
        for item in [['101','OUT_OF_SCOPE',True],['101','IN_SCOPE',False]]:
            self.assertEqual(check([base],[item]),'CHECK_SCOPE_OR_GEOMETRY')

    def setUp(self):
        self.src=[dict(name='Example',type='school',lng=0,lat=1) for i in range(427)]
        self.old=[dict(facility_id=f'baseline-facility:{i:03d}',facility_type='school',
            facility_name='Example',latitude='1',longitude='0',candidate_base_parcel_ids='12',
            other_intersecting_parcel_ids='',point_match_status='SINGLE_BASE_PARCEL_INTERIOR',
            candidate_base_parcel_count='1') for i in range(1,428)]
        self.data=dict(checks=a['EXPECTED'][:],housing=dict(records=98601,links=98603,
            complete=0,missing_links=0,scope_issues=0),points=[dict(ordinal=i,attrs=s,
            facility_id=f'v06-point-{i}',disposition='REVIEW_REQUIRED',category='school',
            name='Example',x=0,y=1,matches=[['12','1',True,'IN_SCOPE']],address_leads=[])
            for i,s in enumerate(self.src,1)])

    def audit(self):
        return a['reconcile'](self.data,self.src,self.old,lambda x,y:'inside')

    def test_no_automatic_approval(self):
        self.assertEqual({r['decision'] for r in self.audit()},{'REVIEW_REQUIRED'})

    def test_swapped_ids(self):
        self.data['points'].reverse()
        with self.assertRaisesRegex(ValueError,'Identity drift'):
            self.audit()

    def test_same_count_wrong_parcel(self):
        self.old[90]['candidate_base_parcel_ids']='13'
        with self.assertRaisesRegex(ValueError,'Parcel mismatch'):
            self.audit()

    def test_boundary_disagreement(self):
        self.data['points'][0]['matches'][0][2]=False
        with self.assertRaisesRegex(ValueError,'Point relationship'):
            self.audit()

    def test_ledger_gap(self):
        self.data['checks'][2]=1
        with self.assertRaisesRegex(ValueError,'database state'):
            self.audit()

    def test_missing_link(self):
        self.data['housing']['missing_links']=1
        with self.assertRaisesRegex(ValueError,'Housing link'):
            self.audit()
