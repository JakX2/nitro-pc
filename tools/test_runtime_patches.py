"""Exercise real fingerprint-checked patches on the pinned public WiiKit sources."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parent
WIIKIT = os.environ.get('NITRO_TEST_WIIKIT')
CASES = (
    ('cp_first.py', 'hw.cpp', b'NITRO_CP_FIRST'),
    ('strict_disc.py', 'disc.cpp', b'WIIKIT_STRICT_DISC'),
    ('queue_diagnostics.py', 'video.cpp', b'NITRO_QUEUE_DIAG'),
)


@unittest.skipUnless(WIIKIT, 'set NITRO_TEST_WIIKIT to the pinned source checkout')
class PatchGenerators(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.upstream = Path(WIIKIT)/'runtime'

    def invoke(self, script, source, out):
        return subprocess.run([sys.executable, str(TOOLS/script), str(source), str(out)],
                              capture_output=True, text=True)

    def test_exact_sources_lf_and_crlf(self):
        for script, name, marker in CASES:
            with self.subTest(script=script):
                raw = (self.upstream/name).read_bytes().replace(b'\r\n', b'\n')
                outputs = []
                for ending in ('lf', 'crlf'):
                    src = self.root/(ending+'-'+name)
                    dst = self.root/('patched-'+ending+'-'+name)
                    src.write_bytes(raw if ending == 'lf' else raw.replace(b'\n', b'\r\n'))
                    original = src.read_bytes()
                    result = self.invoke(script, src, dst)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(src.read_bytes(), original)
                    result = dst.read_bytes()
                    self.assertNotEqual(result, raw)
                    self.assertIn(marker, result)
                    self.assertNotIn(b'\r\n', result)
                    outputs.append(result)
                self.assertEqual(outputs[0], outputs[1])

    def test_modified_input_rejected(self):
        for script, name, _ in CASES:
            with self.subTest(script=script):
                src = self.root/name
                dst = self.root/('patched-'+name)
                src.write_bytes((self.upstream/name).read_bytes()+b'\n// modified\n')
                self.assertNotEqual(self.invoke(script, src, dst).returncode, 0)
                self.assertFalse(dst.exists())

    def test_existing_output_preserved(self):
        for script, name, _ in CASES:
            with self.subTest(script=script):
                dst = self.root/('patched-'+name)
                dst.write_bytes(b'preserve this')
                self.assertNotEqual(self.invoke(script, self.upstream/name, dst).returncode, 0)
                self.assertEqual(dst.read_bytes(), b'preserve this')

    def test_wait_disc_uses_exact_strict_output(self):
        strict = self.root/'strict.cpp'
        result = self.invoke('strict_disc.py', self.upstream/'disc.cpp', strict)
        self.assertEqual(result.returncode, 0, result.stderr)
        raw = strict.read_bytes()
        outputs = []
        for ending in ('lf', 'crlf'):
            src = self.root/(ending+'-strict.cpp')
            dst = self.root/(ending+'-wait.cpp')
            src.write_bytes(raw if ending == 'lf' else raw.replace(b'\n', b'\r\n'))
            result = self.invoke('wait_disc.py', src, dst)
            self.assertEqual(result.returncode, 0, result.stderr)
            output = dst.read_bytes()
            self.assertIn(b'NITRO_DISC_WAIT_SECONDS', output)
            self.assertNotIn(b'\r\n', output)
            outputs.append(output)
        self.assertEqual(outputs[0], outputs[1])


if __name__ == '__main__':
    unittest.main()
