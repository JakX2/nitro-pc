import struct
import tempfile
import unittest
from pathlib import Path
from stage_assets import index, choose, stage


def fixture():
    # root, file, two same-named files in separate directories, one empty file.
    names = bytearray(b'\0')
    def n(s):
        off = len(names); names.extend(s.encode() + b'\0'); return off
    rows = [(0x01000000, 0, 7), (n('intro.vp6'), 0, 3),
            (0x01000000 | n('A'), 0, 4), (n('TEXTURES.BIN'), 0, 4),
            (0x01000000 | n('B'), 0, 6), (n('TEXTURES.BIN'), 0, 4),
            (n('empty.bin'), 0, 0)]
    return b''.join(struct.pack('>III', *r) for r in rows) + names


class Stage(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.paths, self.names = index(fixture())

    def tearDown(self):
        self.tmp.cleanup()

    def file(self, name, data):
        p = self.root / name
        p.write_bytes(data)
        return p

    def test_connector_suffix(self):
        self.assertEqual(choose(self.file('intro.vp6.bin', b'abc'), self.paths, self.names), 'intro.vp6')

    def test_ambiguous(self):
        p = self.file('TEXTURES.BIN', b'abcd')
        with self.assertRaises(ValueError):
            choose(p, self.paths, self.names)
        self.assertEqual(choose(p, self.paths, self.names, 'A/TEXTURES.BIN'), 'A/TEXTURES.BIN')

    def test_wrong_size(self):
        p = self.file('intro.vp6', b'a')
        with self.assertRaises(ValueError):
            choose(p, self.paths, self.names, 'intro.vp6')

    def test_existing(self):
        src = self.file('intro.vp6', b'abc')
        root = self.root/'files'
        self.assertEqual(stage(src, root, 'intro.vp6', 3), 'staged')
        self.assertEqual(stage(src, root, 'intro.vp6', 3), 'unchanged')
        src.write_bytes(b'xyz')
        with self.assertRaises(ValueError):
            stage(src, root, 'intro.vp6', 3)
        self.assertEqual((root/'intro.vp6').read_bytes(), b'abc')

    def test_empty(self):
        src = self.file('empty.bin', b'')
        self.assertEqual(choose(src, self.paths, self.names), 'empty.bin')
        self.assertEqual(stage(src, self.root/'files', 'empty.bin', 0), 'staged')


if __name__ == '__main__':
    unittest.main()
