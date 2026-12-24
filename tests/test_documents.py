"""Offline document controls, 2026-12-24."""
from pathlib import Path
import runpy,tempfile,unittest
from unittest.mock import patch

m=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/documents'))
pdf=b'%PDF-1.4\nfixture\n%%EOF'

class Documents(unittest.TestCase):
    def test_rejected_responses(self):
        for data in [b'<html>login</html>',b'%PDF-1.4',b'%%EOF']:
            with self.assertRaises(ValueError):
                m['validate'](data,None)
        with self.assertRaises(ValueError):
            m['validate'](pdf,'0'*64)

    def test_reuse_and_tamper(self):
        with tempfile.TemporaryDirectory() as tmp,patch.dict(m['collect'].__globals__,out=Path(tmp)):
            pair=('fixture',dict(url='https://example.org/f',sha256=m['validate'](pdf,None)))
            def fetch(args,**kwargs):
                Path(args[-2]).write_bytes(pdf)
            with patch('subprocess.run',side_effect=fetch) as runner:
                initial=m['collect'](pair)
                self.assertEqual(initial,m['collect'](pair))
                self.assertEqual(runner.call_count,1)
                p=Path(tmp)/'fixture.pdf'
                p.write_bytes(pdf+b'edited')
                with self.assertRaises(ValueError):
                    m['collect'](pair)
                self.assertEqual(p.read_bytes(),pdf+b'edited')

    def test_grouping(self):
        v=dict(INSTRUMENT_NO='D123456789',DEED_BOOK='000',DEED_PAGE='000')
        w=dict(v,INSTRUMENT_NO='000',DEED_BOOK='0042',DEED_PAGE='001')
        groups=m['lookup']({'1':v,'2':v,'3':w,'4':dict(v,INSTRUMENT_NO=None)})
        self.assertEqual(groups,{'instrument/D123456789':['1','2'],'volume/42/1':['3'],'manual/4':['4']})

    def test_inbox(self):
        work=dict(county={'volume/42/1':[]},schools={},childcare={},parks={})
        with tempfile.TemporaryDirectory() as tmp,patch.dict(m['inbox'].__globals__,out=Path(tmp)):
            m['inbox'](work)
            p=Path(tmp)/'inbox'/'volume-42-1.pdf'
            p.write_bytes(pdf)
            self.assertEqual(len(m['inbox'](work)[1]),1)
            p.unlink()
            p.symlink_to(Path(tmp)/'missing')
            with self.assertRaises(ValueError):
                m['inbox'](work)

    def test_missing_pin_leaves_previous_review(self):
        import json
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            root.chmod(0o700)
            folder=root/'documents'
            folder.mkdir(mode=0o700)
            prior=folder/'review.json'
            prior.write_text('{"inbox":{},"prior":true}')
            r={'snapshot':'fixture'}
            for k in ['boundary-review','latest']:
                (root/(k+'.json')).write_text(json.dumps(r))
            work=dict(county={},parks={},schools={},childcare={})
            with patch.dict(m['main'].__globals__,base=root,out=folder,replay=lambda:r,
                            queues=lambda _:work,catalog={'fixture':{'sha256':'abc'}},
                            collect=lambda pair:('fixture',dict(status='UNAVAILABLE_OR_CHANGED'))):
                with self.assertRaisesRegex(SystemExit,'PINNED DOCUMENTS PENDING'):
                    m['main']()
            self.assertTrue(json.loads(prior.read_text())['prior'])
            self.assertTrue((folder/'attempt.json').is_file())
