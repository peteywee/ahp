"""Synthetic records only. 2026-12-24."""
from pathlib import Path
import collections,runpy,sqlite3,tempfile,unittest,zipfile
from unittest.mock import patch

t=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/track'))
a=t['a']

def example():
    districts=[k for k,v in a['routes'].items() if v]
    many={'ARLINGTON ISD':63,'MANSFIELD ISD':17,'UPLIFT EDUCATION':3,
          'NEWMAN INTERNATIONAL ACADEMY OF ARLINGTON':3,'INTERNATIONAL LEADERSHIP OF TEXAS (ILTEXAS)':2}
    rows=[]
    for owner in districts:
        for _ in range(many.get(owner,1)):
            rows.append((len(rows),dict(CAMPNAME='Example',DISTNAME=owner),None))
    sch={str(i):dict(campus=str(i).zfill(9),flags=[]) for i,p,g in rows}
    parks={str(i):dict(key=str(i),acquisition_index={'Name1':'Park '+str(i)}) for i in range(103)}
    county={str(i):dict(ACCOUNT=str(i).zfill(8)) for i in range(269)}
    r=dict(schools=sch,parks=parks,records=dict(county=county))
    care={str(i):dict(operation_id=str(i),operation_number=str(100000+i)+('- 123' if i>180 else ''),
          operation_type='Licensed Center' if i<110 else 'Listed Family Home',conditions='NO') for i in range(204)}
    q=dict(county={'manual/'+x:[x] for x in county},parks={x:dict(inbox_label=x,references=[]) for x in parks},
           schools=sch,childcare=care,additional_tea_ids=[],private_school_ids=[])
    with patch.dict(a['assemble'].__globals__,read=lambda p:list(care.values()),b={'layer':lambda d,k:rows}):
        return a['assemble'](r,q,set(),Path('.'))

class Tracking(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.p=Path(tmp.name)
        self.db=sqlite3.connect(':memory:')
        self.addCleanup(self.db.close)
        t['setup'](self.db)
        self.packets,self.counts=example()
        self.drafts=t['check_all'](self.packets)
        self.d=next(d for d in self.drafts if d['mode']=='EMAIL')

    def test_all(self):
        a['publish'](self.p,self.packets,self.counts,'snapshot')
        path=self.p/'request-drafts.zip'
        drafts=t['compare'](path,self.packets,self.counts,'snapshot')
        self.assertEqual(len(drafts),19)
        self.assertEqual(sum(len(d['keys']) for d in drafts),674)
        self.assertEqual(collections.Counter(d['mode'] for d in drafts),dict(EMAIL=11,FORM=5,PORTAL=2,MANUAL=1))
        for d in drafts:
            self.assertIn('$0.00',d['body'])
            self.assertNotIn(t['OLD'],d['body'])
        with self.assertRaises(ValueError): t['compare'](path,self.packets,self.counts,'different')
        with zipfile.ZipFile(path,'a') as z: z.writestr('extra','unrecognized')
        with self.assertRaises(ValueError): t['compare'](path,self.packets,self.counts,'snapshot')

    def test_dupe_and_overlap(self):
        f=t['prepare'](self.db,self.d,self.p)
        self.assertIn(b'X-Unsent: 1',f.read_bytes())
        with self.assertRaises(ValueError): t['prepare'](self.db,self.d,self.p)
        self.assertEqual(t['state'](self.db,dict(self.d,code='new')),'OVERLAP_HOLD')
        with self.assertRaises(ValueError): t['response'](self.db,f.read_bytes(),self.d['code'],True)

    def test_replies(self):
        t['prepare'](self.db,self.d,self.p)
        data=('Subject: Re: '+self.d['subject']+'\n\nreceived').encode()
        self.assertEqual(t['response'](self.db,data),'REPLY_REVIEW')
        self.assertEqual(t['response'](self.db,data),'DUPLICATE')
        self.assertEqual(t['response'](self.db,data+b' invoice'),'FEE_HOLD')
        self.assertEqual(t['response'](self.db,data+b' acknowledged'),'REPLY_REVIEW')
        self.assertEqual(t['state'](self.db,self.d),'FEE_HOLD')
        self.assertEqual(t['response'](self.db,b'Subject: unknown\n\nhello'),'UNMATCHED')

    def test_hold(self):
        with self.assertRaises(ValueError):
            t['prepare'](self.db,dict(self.d,mode='CHECK'),self.p)

    def test_duplicate_row(self):
        key='drafts/childcare-centers-texas-hhsc.txt'
        self.packets[key]=self.packets[key].replace('100001','100002')
        with self.assertRaises(ValueError): t['check_all'](self.packets)

    def test_staging_twice_and_sent(self):
        for _ in range(2):
            for d in self.drafts:
                if t['state'](self.db,d)=='REVIEW':
                    t['prepare'](self.db,d,self.p)
        self.assertEqual(len(list(self.p.glob('*.eml'))),11)
        self.assertEqual(len(list(self.p.glob('*.txt'))),8)
        data=('Subject: '+self.d['subject']+'\nMessage-ID: <test@example.org>\nDate: Thu, 24 Dec 2026 10:00:00 -0600\nFrom: sender@example.org\n\nrequest').encode()
        self.assertEqual(t['response'](self.db,data,self.d['code'],True),'SENT_RECORDED')
        self.assertEqual(t['response'](self.db,data,self.d['code'],True),'DUPLICATE')

    def test_modified_preparation_stops_refresh(self):
        f=t['prepare'](self.db,self.d,self.p)
        t['verify_prepared'](self.db,self.p)
        f.write_bytes(b'changed')
        with self.assertRaises(ValueError):
            t['verify_prepared'](self.db,self.p)

    def test_upgrade_and_grouping(self):
        changed={'MANARA ACADEMY','NEWMAN INTERNATIONAL ACADEMY OF ARLINGTON',
                 'PREMIER HIGH SCHOOLS','UNIVERSITY OF TEXAS UNIVERSITY CHARTER SCHOOL'}
        for d in self.drafts:
            if d['owner'] not in changed:
                t['prepare'](self.db,d,self.p)
        old={f:f.read_bytes() for f in self.p.iterdir()}
        self.assertEqual(len(old),15)
        for d in self.drafts:
            if t['state'](self.db,d)=='REVIEW':
                t['prepare'](self.db,d,self.p)
        self.assertEqual(len(list(self.p.iterdir())),19)
        self.assertTrue(all(f.read_bytes()==data for f,data in old.items()))
        t['verify_prepared'](self.db,self.p)
        plan=t['batch'](self.db,self.drafts)
        self.assertFalse(plan['transmission_enabled'])
        self.assertEqual(len(plan['groups']),18)
        h=next(g for g in plan['groups'] if g['owner']=='Texas HHSC')
        self.assertEqual(len(h['cases']),2)
        reply=('Subject: Re: '+h['subject']+'\n\nDeposit required').encode()
        self.assertEqual(t['response'](self.db,reply),'UNMATCHED')
        self.assertEqual(t['response'](self.db,reply,allowed_pair=set(h['cases'])),'GROUP FEE_HOLD,FEE_HOLD')
        self.assertEqual(len(t['batch'](self.db,self.drafts)['groups']),17)
        self.assertEqual(t['response'](self.db,reply,allowed_pair=set(h['cases'])),'GROUP DUPLICATE,DUPLICATE')

    def test_manual_subject_and_identifier(self):
        d=next(x for x in self.drafts if x['owner']=='PREMIER HIGH SCHOOLS')
        self.assertEqual(d['subject'],'Public Information Request')
        self.assertIn(d['code'],d['body'])
        self.assertEqual(d['mode'],'MANUAL')
