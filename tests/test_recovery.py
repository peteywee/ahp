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
        self.src = self.root/'current'
        self.src.mkdir()
        mod = runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/auto'))
        self.inspect = mod['inspect_inputs']
        self.restore = mod['restore']
        self.archive = self.root/mod['ARCHIVE_NAME']
        self.payload = {'out/housing/a.csv':b'first','data/b.json':b'second'}
        with zipfile.ZipFile(self.archive,'w') as z:
            for name,data in self.payload.items():
                z.writestr(mod['PREFIX']+name,data)
        manifest=self.src/'MANIFEST.json'
        manifest.write_text(json.dumps({'files':[dict(path=n,sha256=hashlib.sha256(d).hexdigest())
                                                for n,d in self.payload.items()]}))
        self.inspect.__globals__.update(SOURCE=self.src,PIN=mod['digest'](manifest),
                                        ARCHIVE_SHA=mod['digest'](self.archive))
    def test_missing_then_unchanged(self):
        self.restore(self.inspect())
        self.assertEqual(self.inspect(),{})
        for n,d in self.payload.items():
            self.assertEqual((self.src/n).read_bytes(),d)
    def test_tamper(self):
        self.archive.write_bytes(b'invalid')
        with self.assertRaises(RuntimeError): self.restore(self.inspect())
        self.assertEqual(len(self.inspect()),2)
    def test_existing_edited(self):
        p=self.src/'data/b.json'
        p.parent.mkdir()
        p.write_bytes(b'edited')
        with self.assertRaises(RuntimeError): self.inspect()
        self.assertEqual(p.read_bytes(),b'edited')
        self.assertFalse((self.src/'out/housing/a.csv').exists())
    def test_no_overwrite_after_scan(self):
        missing=self.inspect()
        p=self.src/'out/housing/a.csv'
        p.parent.mkdir(parents=True)
        p.write_bytes(b'new')
        with self.assertRaises(FileExistsError): self.restore(missing)
        self.assertEqual(p.read_bytes(),b'new')
