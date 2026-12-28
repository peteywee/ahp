"""Synthetic checks for isolated evidence refresh. 2026-12-24."""
import runpy,tempfile,unittest
from pathlib import Path
from unittest.mock import patch

b=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/evidence-batch'))

class Evidence(unittest.TestCase):
    def test_wrong_id_equal_count(self):
        with self.assertRaises(ValueError):
            b['check_ids']([{'id':8,'properties':{'OID':8}}],[9],'OID')

    def test_duplicate(self):
        with self.assertRaises(ValueError):
            b['check_ids']([{'id':8},{'id':8}],[8,8],'OID')

    def test_agency_identity(self):
        with self.assertRaises(ValueError):
            b['check_ids']([{'id':8,'properties':{'OID':9}}],[8],'OID')

    def test_changed_index(self):
        with self.assertRaises(ValueError):
            b['index_links']('<html>unexpected page</html>')

    def test_address_is_not_identity(self):
        r=dict(name='Center',addr='1 EXAMPLE',sub='Licensed Center')
        op=dict(operation_id='01',operation_name='Center',operation_type=r['sub'],
                operation_status='Y',temporarily_closed='NO')
        def check(*ops):
            return b['care_relation'](r,{r['addr']:ops})[0]
        self.assertEqual(check(op),'EXACT_LEAD')
        self.assertEqual(check(op,op),'MULTIPLE')
        self.assertEqual(check(dict(op,operation_name='Other')),'NAME_REVIEW')
        self.assertEqual(check(dict(op,temporarily_closed='YES')),'STATUS_REVIEW')
        self.assertEqual(check(dict(op,operation_status='N')),'STATUS_REVIEW')
        self.assertEqual(check(dict(op,operation_type='Other')),'TYPE_REVIEW')
        self.assertEqual(check(),'NO_EXACT_ADDRESS')

    def test_failed_fetch_preserves_last_pointer(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            last=root/'latest.json'
            last.write_text('previous')
            def fail(*args):
                raise ValueError('source unavailable')
            with patch.dict(b['main'].__globals__,BASE=root,fetch=fail,local_inputs=lambda repair:0),patch('sys.argv',['batch','refresh']):
                with self.assertRaisesRegex(ValueError,'source unavailable'):
                    b['main']()
            self.assertEqual(last.read_text(),'previous')
            self.assertEqual(list(root.glob('snapshot-*')),[])

    def test_unsafe_pointer(self):
        with self.assertRaises(ValueError):
            b['snapshot'](dict(snapshot='../outside',files={},urls={}))

class EvidenceRecovery(unittest.TestCase):
    def setUp(self):
        import json, zipfile
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.src=Path(tmp.name)/'ahp/current'
        self.src.mkdir(parents=True)
        auto=runpy.run_path(str(b['ROOT']/'bin/auto'))
        archive=self.src.parent/auto['ARCHIVE_NAME']
        self.names=['source_inputs/screening/legal/'+k for k in b['LEGAL']]
        self.names.append('out/screening/facility-parcel-candidates.csv')
        page='city_parcels_page_00000.json'
        index='source_inputs/housing/city_parcels_reconciliation.json'
        self.names.extend(['data/facilities.json','data/arlington-boundary.geojson',
                           'out/housing/source-record-dispositions.csv',index,'source_inputs/housing/'+page])
        entries=[]
        with zipfile.ZipFile(archive,'w') as z:
            for name in self.names+['out/unrelated.csv']:
                data=json.dumps({'pages':[{'path':page}]}) if name==index else name
                z.writestr(auto['PREFIX']+name,data)
                entries.append(dict(path=name,sha256=b['hashlib'].sha256(data.encode()).hexdigest()))
        manifest=self.src/'MANIFEST.json'
        manifest.write_text(json.dumps(dict(files=entries)))
        auto.update(SOURCE=self.src,PIN=b['digest'](manifest),ARCHIVE_SHA=b['digest'](archive))
        auto['restore'].__globals__.update(auto)
        self.run_local=b['local_inputs']
        for ctx in (patch.dict(self.run_local.__globals__,SOURCE=self.src),
                    patch.object(runpy,'run_path',return_value=auto),
                    patch.object(Path,'home',return_value=self.src.parent.parent)):
            ctx.start()
            self.addCleanup(ctx.stop)
        self.archive=archive

    def test_only_missing_then_no_archive_needed(self):
        self.assertEqual(self.run_local(True),9)
        self.archive.unlink()
        self.assertEqual(self.run_local(True),0)
        self.assertFalse((self.src/'out/unrelated.csv').exists())

    def test_verify_never_repairs(self):
        with self.assertRaisesRegex(ValueError,'Missing evidence'):
            self.run_local(False)
        self.assertFalse((self.src/'source_inputs').exists())

    def test_edited_last_file_stops_all_writes(self):
        p=self.src/self.names[-1]
        p.parent.mkdir(parents=True)
        p.write_text('edited')
        with self.assertRaisesRegex(ValueError,'left untouched'):
            self.run_local(True)
        self.assertEqual(p.read_text(),'edited')
        self.assertEqual([p for p in self.src.rglob('*') if p.is_file() and p.name!='MANIFEST.json'],[p])

    def test_link_rejected(self):
        (self.src/'out').symlink_to(self.src.parent)
        with self.assertRaisesRegex(ValueError,'Unsafe evidence directory'):
            self.run_local(True)
        self.assertFalse((self.src/'source_inputs').exists())
