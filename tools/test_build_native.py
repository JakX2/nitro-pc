"""Asset-free orchestration tests; no actual guest translation or CMake build."""
import contextlib
import io
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import build_native

REPORT = '''units 35086 (0 gaps)
entries 35135 (49 inside units)
hooks 31 functions, 0 data symbols
bad targets 0
files 163
'''


class Build(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.disc = self.root/'disc'
        self.wiikit = self.root/'wiikit'
        self.work = self.root/'build-release'
        (self.disc/'sys').mkdir(parents=True)
        for name in ('main.dol', 'fst.bin', 'boot.bin', 'bi2.bin', 'apploader.img'):
            (self.disc/'sys'/name).touch()
        (self.wiikit/'runtime').mkdir(parents=True)
        (self.wiikit/'runtime/rt.h').touch()
        self.icon = self.root/'nitro.ico'
        self.icon.touch()
        self.stages = []
        self.report = REPORT
        self.fail_audio = False
        self.audit = subprocess.CompletedProcess([], 0, 'wrong_size=0', '')

    def fake_run(self, stage, args, work, env):
        self.stages.append((stage, args))
        if stage == 'translate':
            (work/'generated').mkdir()
            (work/'generated/report.txt').write_text(self.report)
        elif stage == 'prepare-audio' and self.fail_audio:
            raise RuntimeError('audio fingerprint mismatch')
        elif stage == 'build':
            (work/'build').mkdir()
            exe = 'nitro.exe' if build_native.os.name == 'nt' else 'wiiboot'
            (work/'build'/exe).write_bytes(b'test')

    def invoke(self, *extra):
        argv = ['build_native.py', '--disc', str(self.disc), '--wiikit', str(self.wiikit),
                '--work', str(self.work), *extra]
        with patch.object(build_native.sys, 'argv', argv), \
             patch.object(build_native, 'run', side_effect=self.fake_run), \
             patch.object(build_native.subprocess, 'run', return_value=self.audit), \
             contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            return build_native.main()

    def names(self):
        return [name for name, _ in self.stages]

    def test_default_preserves_baseline(self):
        self.assertEqual(self.invoke(), 0)
        self.assertNotIn('prepare-audio', self.names())
        self.assertEqual(self.names()[-2:], ['configure', 'build'])
        self.assertIn('-DCMAKE_BUILD_TYPE=Debug', self.stages[-2][1])

    def test_release_audio_and_icon(self):
        self.assertEqual(self.invoke('--config', 'Release', '--audio-experiment',
                                     '--windows-icon', str(self.icon)), 0)
        self.assertEqual(self.names()[-4:], ['translate', 'prepare-audio', 'configure', 'build'])
        self.assertIn('-DCMAKE_BUILD_TYPE=Release', self.stages[-2][1])
        self.assertIn('-DNITRO_WINDOWS_ICON='+str(self.icon.resolve()), self.stages[-2][1])
        self.assertIn(self.work/'generated', self.stages[-3][1])

    def test_configure_only_prepares_audio(self):
        self.assertEqual(self.invoke('--configure-only', '--audio-experiment'), 0)
        self.assertEqual(self.names()[-2:], ['prepare-audio', 'configure'])

    def test_audio_failure_stops_build(self):
        self.fail_audio = True
        self.assertEqual(self.invoke('--audio-experiment'), 1)
        self.assertEqual(self.names()[-1], 'prepare-audio')

    def test_report_failure_stops_before_audio(self):
        self.report = 'invalid report'
        self.assertEqual(self.invoke('--audio-experiment'), 1)
        self.assertEqual(self.names()[-1], 'translate')

    def test_missing_icon_rejected_before_work_creation(self):
        with self.assertRaises(SystemExit) as exc:
            self.invoke('--windows-icon', str(self.root/'missing.ico'))
        self.assertEqual(exc.exception.code, 2)
        self.assertFalse(self.work.exists())
        self.assertFalse(self.stages)

    def test_incomplete_disc_rejected(self):
        self.audit = subprocess.CompletedProcess([], 1, 'wrong_size=0 missing=1', '')
        self.assertEqual(self.invoke('--audio-experiment'), 1)
        self.assertFalse(self.stages)


if __name__ == '__main__':
    unittest.main()
