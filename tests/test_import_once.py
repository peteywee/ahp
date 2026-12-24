"""Integration tests in throwaway, offline PostgreSQL 17 clusters. No housing files needed."""
import runpy
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

root=Path(__file__).resolve().parents[1]
module=runpy.run_path(str(root/'bin/import-once'))
s=module['s']

class Gates(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.work=Path(temp.name)
        self.data=self.work/'temporary'
        s.run('initdb','-D',self.data,'--auth-local=peer','--auth-host=reject','--locale=C.UTF-8','-E','UTF8')
        s.run('postgres','--single','-j','-D',self.data,'postgres',body='CREATE DATABASE ahp;\n\n')
        s.sql(self.data,'ahp','BEGIN; CREATE EXTENSION postgis;\n'+
              '\n'.join((root/'sql'/p).read_text() for p in ['001_schema.sql','002_qa_fixes.sql'])+'\nCOMMIT;')
        s.migrate(self.data,'ahp')
        self.empty=s.summary(self.data,'ahp',False)

    def test_corrupt_ready_backup_prevents_writes(self):
        original=s.restore
        def damaged(folder,expected,dest):
            (folder/'cluster/PG_VERSION').write_text('17\n\n')
            original(folder,expected,dest)
        plan=self.work/'test-plan'
        with patch.dict(s.roundtrip.__globals__,restore=damaged), self.assertRaisesRegex(RuntimeError,'Bad backup'):
            module['offline'](self.data,self.work,self.work,{},plan)
        self.assertFalse(plan.exists())
        self.assertEqual(self.empty,s.summary(self.data,'ahp',False))

    def test_partial_copy_rolls_back(self):
        snapshot=self.work/'ahp.source_snapshot'
        snapshot.write_text('x\ttest\turn:test\t2026-12-24 00:00:00+00\t1\t'+'0'*64+
                            '\t2026-12-24 00:00:01+00\t\\N\n')
        (self.work/'ahp.source_row').write_text('changed')
        expected=dict(self.empty)
        expected['ahp.source_snapshot']=[1,s.sha(snapshot)]
        with self.assertRaisesRegex(RuntimeError,'Changed transfer file'):
            module['transfer'](self.data,self.work,expected)
        self.assertEqual(self.empty,s.summary(self.data,'ahp',False))

    def test_occupied_table_prevents_import(self):
        s.tx(self.data,'ahp',"INSERT INTO facility VALUES('demo','park','fixture');")
        with self.assertRaisesRegex(RuntimeError,'Occupied target'):
            module['transfer'](self.data,self.work,self.empty)

if __name__=='__main__': unittest.main()
