"""Offline regression checks, 2026-12-24."""
import runpy,tempfile,unittest,zipfile
from pathlib import Path

m=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/request-batch'))

class Requests(unittest.TestCase):
    def test_preserve_conflicting_pages_and_merge_duplicate(self):
        refs=[dict(document='exhibit',page=1,lookup=k) for k in ['4624/866','4624/869']]
        q=dict(county={'manual/12':['12'],'volume/4624/866':['99']},
               parks={'example':dict(status='CONFLICT',references=refs)})
        found,manual=m['land'](q)
        self.assertEqual(len(found),2)
        self.assertEqual(len(found['volume/4624/866']),2)
        self.assertEqual(manual,{'manual/12':['12']})

    def test_no_bad_reference(self):
        with self.assertRaises(ValueError):
            m['land'](dict(county={},parks={'example':dict(references=[dict(lookup='raw')])}))

    def test_no_header_injection(self):
        with self.assertRaises(ValueError):
            m['clean']('school\nother')

    def test_one_private_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            run=m['publish']
            self.assertEqual(run(folder,{'example':'a'},{},'s'),'UPDATED')
            self.assertEqual(run(folder,{'example':'a'},{},'s'),'UNCHANGED')
            self.assertEqual(run(folder,{'example':'b'},{},'t'),'UPDATED')
            self.assertEqual(len(list(folder.iterdir())),1)
            path=folder/'request-drafts.zip'
            with zipfile.ZipFile(path,'a') as z:
                z.writestr('unrecognized','keep')
            before=path.read_bytes()
            with self.assertRaises(ValueError):
                run(folder,{'example':'c'},{},'s')
            self.assertEqual(path.read_bytes(),before)
