import stat, json, zipfile, os, signal, errno, sqlite3
from unittest.mock import patch
import test_tracking as fixture
t=fixture.t

import unittest
class Adversarial(unittest.TestCase):
    setUp=fixture.Tracking.setUp
    # Reuse only the fixture and isolate the added checks during discovery.
    def test_policy(self):
        self.assertEqual(t['batch'](self.db,self.drafts)['fee_authorized_cents'],0)
        self.assertEqual(next(d['to'] for d in self.drafts if d['owner']=='MANARA ACADEMY'),'hr@manaraacademy.org')

    def test_archive_policy(self):
        fixture.a['publish'](self.p,self.packets,self.counts,'snapshot')
        path=self.p/'request-drafts.zip'
        with zipfile.ZipFile(path) as z:
            data={k:z.read(k) for k in z.namelist()}
        for field,bad in [('screening','CLEAR'),('requests_sent',1)]:
            with self.subTest(field=field):
                manifest=json.loads(data['manifest.json'])
                manifest[field]=bad
                with zipfile.ZipFile(path,'w') as z:
                    for k,v in data.items():
                        z.writestr(k,json.dumps(manifest) if k=='manifest.json' else v)
                with self.assertRaises(ValueError):
                    t['compare'](path,self.packets,self.counts,'snapshot')

    def test_durability_and_receipts(self):
        synced=[]
        original=os.fsync
        def record(fd):
            synced.append(stat.S_IFMT(os.fstat(fd).st_mode))
            original(fd)
        with patch("os.fsync",side_effect=record):
            t['prepare'](self.db,self.d,self.p)
            self.assertEqual(synced,[stat.S_IFREG,stat.S_IFDIR])
        code=self.d['code']
        for subject,head in [('Cost policy question ',''),('','X-Unsent: 1\n')]:
            data=(f'Subject: {subject}{code}\n{head}From: test@example.org\nMessage-ID: <1@example.org>\nDate: Thu, 24 Dec 2026 10:00:00 -0600\n\nexample').encode()
            with self.subTest(subject=subject),self.assertRaises(ValueError):
                t['response'](self.db,data,code,True)
        data=f'Subject: {code}\nContent-Disposition: attachment; filename="test.pdf"\n\ntest'.encode()
        self.assertEqual(t['response'](self.db,data),'FEE_HOLD')

    def test_ambiguous_price(self):
        t['prepare'](self.db,self.d,self.p)
        for phrase in ['Price TBD','Total due 25.00','We will bill you','Twenty dollars']:
            with self.subTest(phrase=phrase):
                data=('Subject: '+self.d['code']+'\n\n'+phrase).encode()
                self.assertEqual(t['response'](self.db,data),'FEE_HOLD')

    def test_recovery(self):
        for fault in ['SIGKILL','ENOSPC']:
            with self.subTest(fault=fault):
                dest=self.p/fault
                dest.mkdir()
                path=self.p/(fault+'.sqlite')
                def connect():
                    db=sqlite3.connect(path)
                    t['setup'](db)
                    return db
                if fault=='SIGKILL':
                    pid=os.fork()
                    if not pid:
                        old=os.fsync
                        def interrupt(fd):
                            old(fd)
                            os.kill(os.getpid(),signal.SIGKILL)
                        try:
                            with patch('os.fsync',interrupt):
                                t['prepare'](connect(),self.d,dest)
                        finally:
                            os._exit(2)
                    self.assertEqual(os.waitstatus_to_exitcode(os.waitpid(pid,0)[1]),-9)
                else:
                    db=connect()
                    try:
                        with patch('os.fsync',side_effect=OSError(errno.ENOSPC,'disk full')),self.assertRaises(OSError):
                            t['prepare'](db,self.d,dest)
                    finally:
                        db.close()
                db=connect()
                try:
                    self.assertEqual(db.execute('pragma integrity_check').fetchone(),('ok',))
                    try:
                        t['verify_prepared'](db,dest)
                    except ValueError:
                        print(fault,'orphan detected, manual recovery required')
                        raise
                    if t['state'](db,self.d)=='REVIEW':
                        try:
                            t['prepare'](db,self.d,dest)
                        except FileExistsError:
                            self.fail('Verifier missed orphan file and retry failed')
                    self.assertEqual(t['state'](db,self.d),'PREPARED')
                    t['verify_prepared'](db,dest)
                finally:
                    db.close()

    def test_pending_missing_and_conflict(self):
        with patch('os.fsync',side_effect=OSError(errno.ENOSPC,'disk full')),self.assertRaises(OSError):
            t['prepare'](self.db,self.d,self.p)
        f=next(self.p.iterdir())
        original=f.read_bytes()
        self.assertEqual(t['state'](self.db,self.d),'RECOVERY_REQUIRED')
        self.assertFalse(t['batch'](self.db,[self.d])['groups'])
        for bad in [original[:8],b'conflict']:
            f.write_bytes(bad)
            with self.assertRaises(ValueError):
                t['verify_prepared'](self.db,self.p)
            self.assertEqual(f.read_bytes(),bad)
        f.unlink()
        t['verify_prepared'](self.db,self.p)
        self.assertEqual(f.read_bytes(),original)
        self.assertEqual(t['state'](self.db,self.d),'PREPARED')
        f.unlink()
        with self.assertRaises(ValueError):
            t['verify_prepared'](self.db,self.p)

    def test_orphan(self):
        orphan=self.p/'unknown.txt'
        orphan.write_bytes(b'keep')
        with self.assertRaises(ValueError):
            t['verify_prepared'](self.db,self.p)
        self.assertEqual(orphan.read_bytes(),b'keep')

    def test_directory_sync_failure(self):
        with patch('os.fsync',side_effect=[None,OSError(errno.EIO,'io')]),self.assertRaises(OSError):
            t['prepare'](self.db,self.d,self.p)
        self.assertEqual(t['state'](self.db,self.d),'RECOVERY_REQUIRED')
        f=next(self.p.iterdir())
        inode=f.stat().st_ino
        t['verify_prepared'](self.db,self.p)
        self.assertEqual(f.stat().st_ino,inode)
        self.assertEqual(self.db.execute('SELECT count(*) FROM pending_copy').fetchone()[0],0)
