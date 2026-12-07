import hashlib
from pathlib import Path
import struct
import tempfile
import unittest

from build_installer import LAUNCHER, SYS, disc_files, prepare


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
        self.payload = self.root / 'Private Payload'
        for directory in (self.build, self.generated, self.disc / 'sys',
                          self.disc / 'files', self.system, self.repo / 'launcher'):
            directory.mkdir(parents=True)
        for name in ('nitro.exe', 'nitro-pad-capture.exe', 'SDL3.dll', 'libc++.dll',
                     'unrelated.dll', 'private.bin'):
            (self.build / name).write_bytes(b'fixture')
        (self.system / 'kernel32.dll').write_bytes(b'system')
        (self.generated / 'symbols.tsv').write_text('symbols')
        (self.generated / 'recomp_0.cpp').write_text('private translation')
        (self.repo / 'Nitro Launcher.cmd').write_text('launcher')
        for name in LAUNCHER:
            (self.repo / 'launcher' / name).write_text('fixture')
        (self.repo / 'launcher/test_secret.ps1').write_text('not part of payload')
        for name in SYS:
            (self.disc / 'sys' / name).write_bytes(b'fixture')
        (self.disc / 'sys/boot.bin').write_bytes(b'R7XE69')
        self.dol = hashlib.sha256(b'fixture').hexdigest()
        # Two files in the FST; one is intentionally zero-sized.
        fst = struct.pack('>III', 0x01000000, 0, 3)
        fst += struct.pack('>III', 0, 0, 3)
        fst += struct.pack('>III', 6, 0, 0)
        fst += b'a.bin\0empty.bin\0'
        (self.disc / 'sys/fst.bin').write_bytes(fst)
        (self.disc / 'files/a.bin').write_bytes(b'abc')
        (self.disc / 'files/empty.bin').write_bytes(b'')
        (self.disc / 'files/unlisted.bin').write_bytes(b'not in FST')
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
                       lambda p: self.deps[p.name], self.dol)

    def test_exact_payload(self):
        self.assertEqual(self.stage(), 7)
        paths = {p.relative_to(self.payload).as_posix()
                 for p in self.payload.rglob('*') if p.is_file()}
        expected = {'nitro.exe', 'nitro-pad-capture.exe', 'SDL3.dll',
                    'libc++.dll', 'symbols.tsv', 'Nitro Launcher.cmd',
                    'game-data/files/a.bin', 'game-data/files/empty.bin'}
        expected.update('game-data/sys/' + n for n in SYS)
        expected.update('launcher/' + n for n in LAUNCHER)
        self.assertEqual(paths, expected)
        self.assertEqual((self.payload / 'game-data/files/a.bin').read_bytes(), b'abc')
        with self.assertRaisesRegex(ValueError, 'already exists'):
            self.stage()

    def test_wrong_disc_rejected(self):
        with self.assertRaisesRegex(ValueError, 'Unsupported main.dol'):
            disc_files(self.disc, 'wrong')
        (self.disc / 'files/a.bin').write_bytes(b'wrong size')
        with self.assertRaisesRegex(ValueError, 'Unexpected file size'):
            self.stage()
        self.assertFalse(self.payload.exists())

    def test_missing_dll_cleanup(self):
        (self.build / 'libc++.dll').unlink()
        with self.assertRaisesRegex(ValueError, 'Unresolved dependency'):
            self.stage()
        self.assertFalse(self.payload.exists())
        self.assertEqual(list(self.root.glob('.nitro-payload-*')), [])


if __name__ == '__main__':
    unittest.main()
