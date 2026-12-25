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
            shutil.copy(ROOT/'bin/pipeline',repo/'bin')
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
 show) if [[ $5 == ActiveState ]]; then echo active; else echo enabled; fi;;
 start) exit "$FAIL";;
esac
""")
            ctl.chmod(0o700)
            cron=home/'crontab'
            cron.write_text('#!/bin/bash\nexit 0\n')
            cron.chmod(0o700)
            ret=subprocess.run(['bash',ROOT/'bin/enable-pipeline',call('git','rev-parse','HEAD')],cwd=repo,env=env,timeout=10)
            self.assertEqual(ret.returncode,fail)
            log=(home/'log').read_text()
            old='ahp-backup.timer ahp-check.timer ahp-evidence.timer ahp-documents.timer'
            self.assertIn('disable --now '+old,log)
            if fail:
                self.assertIn('enable --now '+old,log)
                self.assertNotIn('enable --now ahp-pipeline.timer',log)
            else:
                self.assertIn('enable --now ahp-pipeline.timer',log)
    def test_switch(self):
        self.simulate(0)
    def test_rollback(self):
        self.simulate(1)
