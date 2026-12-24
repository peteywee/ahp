"""Synthetic schedule and recovery safeguards. Never access the live database."""
import json
import runpy
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

backup=runpy.run_path(str(Path(__file__).resolve().parents[1]/'bin/backup'))
s=backup['s']

class BackupTests(unittest.TestCase):
    def test_rotation_only_owned_verified(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            copies=[]
            for i in range(1,10):
                folder=root/f'daily-2026120{i}T010203000000Z'
                folder.mkdir()
                copies.append(folder)
                (folder/'verified.json').write_text(json.dumps(
                    dict(id=folder.name,format=backup['PRIVATE'],status='PASS')))
            for name in ['manual','daily-20261210T010203000000Z','.pending-test']:
                (root/name).mkdir()
            with self.assertRaisesRegex(RuntimeError,'Replacement'):
                backup['prune'](root,root/'manual')
            self.assertTrue(all(p.exists() for p in copies))
            backup['prune'](root,copies[0])
            self.assertEqual([p.exists() for p in copies],[True]+[False]*8)
            self.assertEqual(len(list(root.iterdir())),4)
            self.assertEqual(backup['archives'](root),[copies[0]])

    def test_no_overlapping_runs(self):
        with tempfile.TemporaryDirectory() as d, backup['lock'](Path(d)):
            with self.assertRaises(BlockingIOError):
                with backup['lock'](Path(d)):
                    self.fail('concurrent lock')

    def test_failed_recovery_does_not_publish_or_rotate(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            previous=root/'daily-20261223T010203000000Z'
            previous.mkdir()
            (previous/'verified.json').write_text(json.dumps(
                dict(id=previous.name,format=backup['PRIVATE'],status='PASS')))
            live=root/'pg'
            live.mkdir()
            (live/'PG_VERSION').write_text('17')
            (live/'ahp-receipt.json').write_bytes((backup['ROOT']/'docs/lab-test.json').read_bytes())
            with patch.object(s,'LIVE',live), patch.object(s,'backup',return_value='test'), \
                 patch.dict(backup['capture'].__globals__,STORE=root,
                    restore_test=lambda *args: (_ for _ in ()).throw(RuntimeError('bad copy')),
                    prune=lambda *_: self.fail('premature rotation')):
                with self.assertRaisesRegex(RuntimeError,'bad copy'):
                    backup['capture']()
            self.assertEqual(list(root.glob('daily-*')),[previous])
            self.assertEqual(backup['archives'](root),[previous])

    def test_strict_online_source_and_backup_verification(self):
        calls=[]
        def run(program,*args):
            calls.append((program,args))
            return f'{s.LIVE}||17|f|0|220093'
        with patch.object(s,'run',side_effect=run):
            backup['online_copy'](Path('fixture'))
        self.assertEqual([a[0] for a in calls],['psql','pg_basebackup','pg_verifybackup'])
        self.assertIn('--manifest-checksums=SHA256',calls[1][1])
        with patch.object(s,'run',return_value='wrong cluster') as mock:
            with self.assertRaisesRegex(RuntimeError,'Refusing'):
                backup['online_copy'](Path('fixture'))
            self.assertEqual(mock.call_count,1)

if __name__=='__main__': unittest.main()
