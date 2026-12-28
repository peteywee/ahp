"""Offline fixture tests. No local AHP data or database required."""
import hashlib
import json
import runpy
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

class Recovery(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.home = patch.object(Path,'home',return_value=self.root)
        self.home.start()
        self.addCleanup(self.home.stop)
        self.src = self.root/'ahp/current'
        self.src.mkdir(parents=True)
        mod = runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/auto'))
        self.inspect = mod['inspect_inputs']
        self.restore = mod['restore']
        self.archive = self.src.parent/mod['ARCHIVE_NAME']
        self.payload = {'out/housing/a.csv':b'first','data/b.json':b'second'}
        with zipfile.ZipFile(self.archive,'w') as z:
            for name,data in self.payload.items():
                z.writestr(mod['PREFIX']+name,data)
        manifest=self.src/'MANIFEST.json'
        manifest.write_text(json.dumps({'files':[dict(path=n,sha256=hashlib.sha256(d).hexdigest())
                                                for n,d in self.payload.items()]}))
        self.assertEqual(mod['SOURCE'],self.src)
        self.inspect.__globals__.update(PIN=mod['digest'](manifest),
                                        ARCHIVE_SHA=mod['digest'](self.archive))
    def test_missing_then_unchanged(self):
        self.restore(self.inspect())
        self.assertEqual(self.inspect(),{})
        for n,d in self.payload.items():
            self.assertEqual((self.src/n).read_bytes(),d)
    def test_tamper(self):
        self.archive.write_bytes(b'invalid')
        missing=self.inspect()
        with self.assertRaisesRegex(RuntimeError,'no verified local ZIP'): self.restore(missing)
        self.assertEqual(len(self.inspect()),2)
    def test_existing_edited(self):
        p=self.src/'data/b.json'
        p.parent.mkdir()
        p.write_bytes(b'edited')
        with self.assertRaisesRegex(RuntimeError,'Existing input differs, left untouched'): self.inspect()
        self.assertEqual(p.read_bytes(),b'edited')
        self.assertFalse((self.src/'out/housing/a.csv').exists())
    def test_no_overwrite_after_scan(self):
        missing=self.inspect()
        p=self.src/'out/housing/a.csv'
        p.parent.mkdir(parents=True)
        p.write_bytes(b'new')
        with self.assertRaises(FileExistsError): self.restore(missing)
        self.assertEqual(p.read_bytes(),b'new')

    def test_wrong_root_refused(self):
        wrong=self.root/'current'
        wrong.mkdir()
        (wrong/"MANIFEST.json").write_bytes((self.src/"MANIFEST.json").read_bytes())
        with patch.dict(self.inspect.__globals__,SOURCE=wrong):
            with self.assertRaisesRegex(RuntimeError,'Linked or missing source root'):
                self.inspect()
            with self.assertRaisesRegex(RuntimeError,'Linked or missing source root'):
                self.restore({'data/b.json':'bad'})
        self.assertEqual(list(wrong.iterdir()),[wrong/"MANIFEST.json"])
