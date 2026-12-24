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
            with patch.dict(b['main'].__globals__,BASE=root,fetch=fail),patch('sys.argv',['batch','refresh']):
                with self.assertRaisesRegex(ValueError,'source unavailable'):
                    b['main']()
            self.assertEqual(last.read_text(),'previous')
            self.assertEqual(list(root.glob('snapshot-*')),[])

    def test_unsafe_pointer(self):
        with self.assertRaises(ValueError):
            b['snapshot'](dict(snapshot='../outside',files={},urls={}))
