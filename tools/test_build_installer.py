from pathlib import Path
import tempfile
import unittest

from build_installer import LAUNCHER, prepare


class InstallerPayloadTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.owner = self.root / 'Owner Nitro'
        self.repo = self.root / 'checkout'
        self.build = self.owner / 'build-release/build'
        self.generated = self.owner / 'build-release/generated'
        self.disc = self.owner / 'nitro unpacked'
        self.system = self.root / 'System32'
        self.extractor = self.owner / 'disc-importer/dist'
        self.payload = self.root / 'Private Payload'
        for directory in (self.build, self.generated, self.disc / 'sys',
                          self.disc / 'files', self.system, self.repo / 'launcher', self.repo / 'installer', self.extractor):
            directory.mkdir(parents=True)
        for name in ('nitro.exe', 'nitro-pad-capture.exe', 'SDL3.dll', 'libc++.dll',
                     'unrelated.dll', 'private.bin'):
            (self.build / name).write_bytes(b'fixture')
        (self.system / 'kernel32.dll').write_bytes(b'system')
        (self.extractor / 'nitro-disc-import.exe').write_bytes(b'helper')
        (self.extractor / 'EXTRACTOR-LICENSES.txt').write_text('notices')
        (self.extractor / 'private.iso').write_bytes(b'not a payload file')
        (self.generated / 'symbols.tsv').write_text('symbols')
        (self.generated / 'recomp_0.cpp').write_text('private translation')
        (self.repo / 'Nitro Launcher.cmd').write_text('launcher')
        for name in LAUNCHER:
            (self.repo / 'launcher' / name).write_text('fixture')
        (self.repo / 'launcher/test_secret.ps1').write_text('not part of payload')
        (self.repo / 'installer/GAME-DATA.txt').write_text('instructions')
        (self.owner / 'fonts').mkdir()
        (self.owner / 'fonts/font_western.bin').write_bytes(b'private font')
        (self.owner / 'nfsnitro.ico').write_bytes(b'private icon')
        for name in ('main.dol','fst.bin','boot.bin','bi2.bin','apploader.img'):
            (self.disc / 'sys' / name).write_bytes(b'fixture')
        (self.disc / 'sys/boot.bin').write_bytes(b'R7XE69')
        (self.disc / 'files/a.bin').write_bytes(b'private retail asset')
        for name in ('nand', 'logs'):
            (self.owner / name).mkdir()
            (self.owner / name / 'secret').write_bytes(b'private')
        (self.owner / 'nitro_pc.ini').write_text('private settings')
        (self.owner / 'nitro_keys_custom.txt').write_text('private mapping')
        self.deps = {'nitro.exe': ['SDL3.dll', 'kernel32.dll'],
                     'nitro-pad-capture.exe': ['SDL3.dll'],
                     'SDL3.dll': ['libc++.dll'], 'libc++.dll': ['kernel32.dll']}

    def stage(self):
        return prepare(self.owner, self.payload, self.repo, self.system,
                       lambda p: self.deps[p.name])

    def test_exact_payload(self):
        self.assertEqual(self.stage(), 7 + len(LAUNCHER))
        paths = {p.relative_to(self.payload).as_posix()
                 for p in self.payload.rglob('*') if p.is_file()}
        expected = {'nitro.exe', 'nitro-pad-capture.exe', 'SDL3.dll',
                    'libc++.dll', 'symbols.tsv', 'Nitro Launcher.cmd', 'GAME-DATA.txt',
                    'nitro-disc-import.exe', 'EXTRACTOR-LICENSES.txt'}
        expected.update('launcher/' + n for n in LAUNCHER)
        self.assertEqual(paths, expected)
        self.assertFalse((self.payload / 'game-data').exists())
        with self.assertRaisesRegex(ValueError, 'already exists'):
            self.stage()

    def test_no_disc_required(self):
        import shutil
        shutil.rmtree(self.disc)
        self.stage()
        self.assertFalse((self.payload / 'game-data').exists())

    def test_missing_dll_cleanup(self):
        (self.build / 'libc++.dll').unlink()
        with self.assertRaisesRegex(ValueError, 'Unresolved dependency'):
            self.stage()
        self.assertFalse(self.payload.exists())
        self.assertEqual(list(self.root.glob('.nitro-payload-*')), [])


if __name__ == '__main__':
    unittest.main()
