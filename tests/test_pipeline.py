import contextlib, io, json, runpy, tempfile, unittest
from pathlib import Path
root = Path(__file__).resolve().parents[1]
run = runpy.run_path(str(root/'bin/pipeline'))['run']

class Pipeline(unittest.TestCase):
    def exercise(self, fail='', only=None):
        calls=[]
        with tempfile.TemporaryDirectory() as d, contextlib.redirect_stdout(io.StringIO()):
            def worker(stage):
                calls.append(stage)
                if stage == 'backup':
                    self.assertEqual(run(Path(d),worker),75)
                if stage == fail:
                    return 1
                return 0
            rc=run(Path(d),worker,only)
            rows=[json.loads(x) for x in (Path(d)/'runs.jsonl').read_text().splitlines()]
            self.assertEqual(len({r['run'] for r in rows}),1)
            self.assertEqual(rows[-1]['status'],'FAIL' if fail else 'PASS')
            self.assertEqual(rc,int(bool(fail)))
            return calls,rows

    def test_order_and_lock(self):
        self.assertEqual(self.exercise()[0],['backup','check','evidence','documents'])
    def test_block(self):
        calls,rows=self.exercise('evidence')
        self.assertEqual(calls,['backup','check','evidence'])
        self.assertEqual(rows[-2]['status'],'BLOCKED')
    def test_isolation(self):
        for failed in ['check','backup','documents']:
            self.assertEqual(len(self.exercise(failed)[0]),4)
    def test_retry(self):
        self.assertEqual(self.exercise(only='documents')[0],['evidence','documents'])
        self.assertEqual(self.exercise(only='check')[0],['check'])
    def test_single_timer(self):
        self.assertEqual([p.name for p in (root/'systemd').glob('ahp-*.timer')],['ahp-pipeline.timer'])
        timer=(root/'systemd/ahp-pipeline.timer').read_text()
        self.assertIn('02:00:00 America/Chicago',timer)
        self.assertIn('Persistent=true',timer)
    def test_guard(self):
        service=(root/'systemd/ahp-documents.service').read_text()
        self.assertIn('evidence-batch verify',service)
        self.assertNotIn('ahp-evidence.timer',service)

class Catchup(unittest.TestCase):
    def setUp(self):
        import datetime
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder=Path(temp.name)
        self.calls=[]
        self.now=datetime.datetime.fromisoformat
    def execute(self, at, **kw):
        with contextlib.redirect_stdout(io.StringIO()):
            return run(self.folder,lambda x:self.calls.append(x) or 0,
                       clock=lambda:self.now(at),due=True,**kw)
    def test_off_for_days(self):
        for day in (20,24,24):
            self.assertEqual(self.execute(f'2026-12-{day}T10:00:00-06:00'),0)
        self.assertEqual(len(self.calls),8)
    def test_before_and_after(self):
        for time in ('23:00','01:59','02:00','02:01'):
            day=23 if time=='23:00' else 24
            self.execute(f'2026-12-{day}T{time}:00-06:00')
        self.assertEqual(len(self.calls),8)
    def test_interrupted(self):
        with self.assertRaises(KeyboardInterrupt),contextlib.redirect_stdout(io.StringIO()):
            run(self.folder,lambda x: (_ for _ in ()).throw(KeyboardInterrupt()),due=True)
        self.execute('2026-12-24T12:00-06:00')
        self.assertEqual(len(self.calls),4)
    def test_failure_retry(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(run(self.folder,lambda x:1,due=True),1)
        self.assertFalse((self.folder/'completed.json').exists())
        self.execute('2026-12-24T12:00-06:00')
        self.assertEqual(len(self.calls),4)
    def test_partial(self):
        self.execute('2026-12-24T12:00-06:00',only='check')
        self.execute('2026-12-24T12:01-06:00')
        self.assertEqual(len(self.calls),5)
    def test_dst(self):
        for at in ['2027-03-14T01:59-06:00','2027-03-14T03:00-05:00','2027-03-14T03:01-05:00']:
            self.execute(at)
        self.assertEqual(len(self.calls),8)
    def test_startup_wiring(self):
        self.assertIn('OnStartupSec=1s',(root/'systemd/ahp-pipeline.timer').read_text())
        self.assertIn('ahp-pipeline --due',(root/'systemd/ahp-pipeline.service').read_text())
    def test_cross_deadline(self):
        times=iter(self.now('2026-12-24T'+t+':00-06:00') for t in ['01:59','02:01','02:01','02:02'])
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(run(self.folder,lambda x:self.calls.append(x) or 0,due=True,clock=lambda:next(times)),0)
        self.assertEqual(len(self.calls),8)


class ScheduledRecovery(unittest.TestCase):
    def setUp(self):
        import datetime, shutil, os
        from unittest.mock import patch
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        commands = self.folder/'.local/bin'
        commands.mkdir(parents=True)
        shutil.copy(root/'bin/pipeline',commands/'ahp-pipeline')
        mask = os.umask(0o077)
        try:
            with patch.object(Path,'home',return_value=self.folder):
                self.runner = runpy.run_path(str(root/'bin/ahp-scheduled-v2'))
        finally:
            os.umask(mask)
        self.day = datetime.date(2026,12,25)
        self.calls = []
        self.log = self.folder/'runs.jsonl'
        self.log.touch()
        self.receipt = self.folder/'completed.json'

    def execute(self):
        with contextlib.redirect_stdout(io.StringIO()):
            return self.runner['execute'](self.folder,lambda s:self.calls.append(s) or 0,lambda:self.day)

    def test_partial_after_interrupt(self):
        with self.assertRaises(KeyboardInterrupt), contextlib.redirect_stdout(io.StringIO()):
            self.runner['execute'](self.folder,lambda s:(_ for _ in ()).throw(KeyboardInterrupt()),lambda:self.day)
        with contextlib.redirect_stdout(io.StringIO()):
            run(self.folder,lambda s:0,only='check',clock=lambda:self.runner['dt'].datetime(2026,12,25,15,tzinfo=self.runner['dt'].timezone.utc))
        with self.assertRaisesRegex(SystemExit,'Unknown outcome for backup'):
            self.execute()
        self.assertEqual(self.calls,[])
        self.assertFalse(self.receipt.exists())

    def test_unbacked_receipt(self):
        self.assertEqual(self.execute(),0)
        self.assertEqual(self.execute(),0)
        self.assertEqual(len(self.calls),4)
        self.log.write_text('')
        with self.assertRaisesRegex(SystemExit,'Receipt does not match'):
            self.execute()
        self.assertEqual(len(self.calls),4)

    def test_stale_checkpoint(self):
        self.assertEqual(self.execute(),0)
        run_id = json.loads(self.receipt.read_text())['run']
        self.receipt.unlink()
        self.log.write_text(''.join(self.log.read_text().splitlines(True)[:-1]))
        stale = self.folder/(run_id+'.tmp')
        stale.write_text('interrupted')
        self.assertEqual(self.execute(),0)
        self.assertEqual(self.execute(),0)
        self.assertEqual(len(self.calls),4)
        self.assertEqual(stale.read_text(),'interrupted')

    def test_out_of_order(self):
        self.execute()
        rows = self.log.read_text().splitlines(True)
        rows[1:5] = rows[3:5] + rows[1:3]
        self.log.write_text(''.join(rows))
        with self.assertRaisesRegex(SystemExit, 'order'):
            self.execute()
        self.assertEqual(len(self.calls), 4)

    def test_torn_log(self):
        self.execute()
        with self.log.open('a') as f:
            f.write('{"run":')
        before = self.log.read_bytes()
        with self.assertRaisesRegex(SystemExit, 'runs.jsonl line 11'):
            self.execute()
        self.assertEqual(self.log.read_bytes(), before)

    def test_commit_interruption(self):
        from unittest.mock import patch
        with patch.dict(self.runner['p'], checkpoint=lambda *args: (_ for _ in ()).throw(OSError('disk full'))):
            with self.assertRaises(OSError):
                self.execute()
        self.assertFalse(self.receipt.exists())
        self.assertEqual(json.loads(self.log.read_text().splitlines()[-1])['stage'], 'pipeline')
        self.assertEqual(json.loads(self.log.read_text().splitlines()[-1])['status'], 'PASS')
        self.assertEqual(self.execute(), 0)
        self.assertEqual(self.execute(), 0)
        self.assertEqual(len(self.calls), 4)

    def test_legacy_incomplete_log(self):
        self.execute()
        self.log.write_text(''.join(self.log.read_text().splitlines(True)[:-1]))
        with self.assertRaisesRegex(SystemExit, 'Receipt does not match'):
            self.execute()

    def test_backup_age(self):
        dt = self.runner['dt']
        now = dt.datetime.fromisoformat('2026-12-26T01:59:00-06:00')
        fresh = self.runner['p']['fresh_backup']
        self.assertTrue(fresh('2026-12-25T08:00:09Z', now))
        for stamp in ('2020-01-01T08:00:09Z','2026-12-25T07:59:59Z',
                      '2026-12-26T10:00:00Z',None,'bad','2026-12-25T12:00:00'):
            self.assertFalse(fresh(stamp,now), stamp)
        self.assertFalse(fresh('2026-12-25T08:00:09Z', now + dt.timedelta(minutes=1)))

    def test_superseded_receipt(self):
        import shutil, subprocess, sys
        self.day = self.runner['day']()
        self.assertEqual(self.execute(), 0)
        def interrupt(stage):
            self.assertEqual(stage, 'backup')
            raise KeyboardInterrupt
        with self.assertRaises(KeyboardInterrupt), contextlib.redirect_stdout(io.StringIO()):
            run(self.folder, interrupt)
        before = self.log.read_bytes(), self.receipt.read_bytes()
        with self.assertRaisesRegex(SystemExit, 'newer full run'):
            self.execute()
        self.assertEqual(len(self.calls), 4)
        self.assertEqual((self.log.read_bytes(), self.receipt.read_bytes()), before)

        state = self.folder/'.local/state/ahp-pipeline'
        state.mkdir(parents=True, mode=0o700)
        for path in (self.log, self.receipt):
            shutil.copy(path, state)
        commands = self.folder/'.local/bin'
        shutil.copy(root/'bin/ahp-scheduled-v2', commands)
        ctl = commands/'systemctl'
        ctl.write_text("""#!/bin/sh
case "$2:$3:$5" in
  show:*:UnitFileState) echo enabled;;
  show:*:LoadState) echo not-found;;
  show:*:ExecStart) echo "$HOME/.local/bin/ahp-scheduled-v2";;
  show:*:Result) echo success;;
  show:ahp-pipeline.timer:*|show:*.path:*) echo active;;
  show:*) echo inactive;;
  *) /usr/bin/touch "$HOME/unexpected"; exit 1;;
esac
""")
        ctl.chmod(0o700)
        for name in ('ahp-resume', 'ahp-status'):
            with self.subTest(name=name):
                result = subprocess.run([sys.executable, '-IB', str(root/'bin'/name)],
                    env={'HOME':str(self.folder), 'PATH':str(commands)},
                    capture_output=True, text=True, timeout=5)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('newer full run', result.stderr)
                self.assertFalse((self.folder/"unexpected").exists())
                self.assertEqual(tuple((state/p.name).read_bytes()
                                       for p in (self.log,self.receipt)), before)

    def test_replacement_receipt(self):
        self.day = self.runner['day']()
        self.assertEqual(self.execute(), 0)
        first = self.receipt.read_bytes()
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(run(self.folder, lambda s: 0), 0)
        self.assertNotEqual(self.receipt.read_bytes(), first)
        self.assertEqual(self.execute(), 0)
        self.assertEqual(len(self.calls), 4)
