"""No user manager, workers or real home required."""
import os, shutil, subprocess, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

class Switch(unittest.TestCase):
    def simulate(self, fail):
        with tempfile.TemporaryDirectory() as tmp:
            home=Path(tmp)
            repo=home/'source'
            units=home/'.config/systemd/user'
            (home/'.local/bin').mkdir(parents=True)
            (repo/'bin').mkdir(parents=True)
            shutil.copytree(ROOT/'systemd',repo/'systemd')
            shutil.copytree(ROOT/'systemd',units,ignore=shutil.ignore_patterns('ahp-pipeline.*'))
            names = ['pipeline','ahp-scheduled-v2','ahp-resume','ahp-status']
            for name in names:
                shutil.copy(ROOT/'bin'/name,repo/'bin')
            env=dict(HOME=tmp,PATH=tmp+':/usr/bin:/bin',FAIL=str(fail),GIT_CONFIG_NOSYSTEM='1')
            def call(*args):
                return subprocess.check_output(args,cwd=repo,env=env,text=True).strip()
            call('git','init','-q')
            call('git','add','.')
            call('git','-c','user.name=test','-c','user.email=test@example.invalid','commit','-qm','test')
            ctl=home/'systemctl'
            ctl.write_text("""#!/bin/bash
echo "$@" >> "$HOME/log"
case "$2" in
 show) if [[ $5 == LoadState ]]; then
         if [[ $MISSING == 1 ]]; then echo not-found; else echo loaded; fi
       elif [[ $5 == ActiveState ]]; then echo active; else echo enabled; fi;;
 start) exit "$FAIL";;
esac
""")
            ctl.chmod(0o700)
            cron=home/'crontab'
            cron.write_text('#!/bin/bash\nexit 0\n')
            cron.chmod(0o700)
            ret=subprocess.run(['bash',ROOT/'bin/enable-pipeline',call('git','rev-parse','HEAD')],cwd=repo,env=env,timeout=10)
            self.assertEqual(ret.returncode,fail)
            for name in names:
                dest = home/'.local/bin'/('ahp-pipeline' if name=='pipeline' else name)
                self.assertEqual(dest.read_bytes(),(repo/'bin'/name).read_bytes())
                self.assertTrue(os.access(dest,os.X_OK))
            override = 'ahp-pipeline.service.d/60-resume.conf'
            self.assertEqual((units/override).read_bytes(),(repo/'systemd'/override).read_bytes())
            self.assertIn('/ahp-scheduled-v2',(units/override).read_text())
            state=home/'.local/state/ahp-pipeline'
            self.assertEqual(state.stat().st_mode & 0o777,0o700)
            self.assertEqual((state/'runs.jsonl').read_bytes(),b'')
            log=(home/'log').read_text()
            old='ahp-backup.timer ahp-check.timer ahp-evidence.timer ahp-documents.timer'
            self.assertIn('disable --now '+old,log)
            if fail:
                self.assertIn('enable --now '+old,log)
                self.assertNotIn('enable --now ahp-pipeline.timer',log)
                env['FAIL']='0'
                env['MISSING']='1'
                (state/'runs.jsonl').write_text('preserve')
                call('bash',str(ROOT/'bin/enable-pipeline'),call('git','rev-parse','HEAD'))
                self.assertEqual((state/'runs.jsonl').read_text(),'preserve')
                self.assertIn('enable --now ahp-pipeline.timer',(home/'log').read_text())
                (state/'runs.jsonl').unlink()
                (state/'completed.json').write_text('{}')
                with self.assertRaises(subprocess.CalledProcessError):
                    call('bash',str(ROOT/'bin/enable-pipeline'),call('git','rev-parse','HEAD'))
                self.assertFalse((state/'runs.jsonl').exists())
            else:
                self.assertIn('enable --now ahp-pipeline.timer',log)
    def test_switch(self):
        self.simulate(0)
    def test_rollback(self):
        self.simulate(1)
