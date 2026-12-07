import hashlib
from pathlib import Path
import struct
import tempfile
import unittest

from disc_import import extract_volume, prepare, safe_relative


class Volume:
    def __init__(self):
        self.ticket = bytes(0x2a4)
        self.tmd = bytes(0x1e4)
        self.data = bytearray(0x10000)
        self.data[:6] = b'R7XE69'
        self.dol = 0x3000
        self.fst = 0x4000
        struct.pack_into('>I', self.data, self.dol, 0x100)
        struct.pack_into('>I', self.data, self.dol + 0x90, 4)
        self.data[self.dol+0x100:self.dol+0x104] = b'code'
        self.hash = hashlib.sha256(self.data[self.dol:self.dol+0x104]).hexdigest()
        self.make_fst(b'car.bin\0', 0x8000, 3)
        self.data[0x8000:0x8003] = b'abc'

    def make_fst(self, names, offset, size):
        fst = struct.pack('>III', 0x01000000, 0, 2)
        fst += struct.pack('>III', 0, offset//4, size) + names
        self.fst_size = len(fst)
        self.data[self.fst:self.fst+len(fst)] = fst

    def boot(self):
        return {'raw': bytes(self.data[:0x440]), 'dol': self.dol,
                'fst': self.fst, 'fst_size': self.fst_size}

    def read(self, offset, size):
        return bytes(self.data[offset:offset+size])


class DiscImportTests(unittest.TestCase):
    def test_extract_exact_files(self):
        v = Volume()
        with tempfile.TemporaryDirectory() as tmp:
            dst = Path(tmp) / 'data with spaces'
            progress = []
            extract_volume(v, len(v.data), dst, lambda p, f: progress.append(p), v.hash)
            self.assertEqual((dst/'files/car.bin').read_bytes(), b'abc')
            self.assertEqual((dst/'ticket.bin').read_bytes(), v.ticket)
            self.assertEqual((dst/'tmd.bin').read_bytes(), v.tmd)
            self.assertEqual(hashlib.sha256((dst/'sys/main.dol').read_bytes()).hexdigest(), v.hash)
            self.assertEqual(progress[-1], 100)
            with self.assertRaisesRegex(ValueError, 'already exists'):
                extract_volume(v, len(v.data), dst, lambda *_: None, v.hash)

    def test_wrong_version_and_invalid_ranges(self):
        v = Volume()
        with self.assertRaisesRegex(ValueError, 'revision'):
            prepare(v, len(v.data))
        v.make_fst(b'car.bin\0', 0x8000, 0x10000)
        with self.assertRaisesRegex(ValueError, 'extent'):
            prepare(v, len(v.data), v.hash)
        for name in ('..', 'CON', 'bad?.bin', 'trailing.'):
            with self.assertRaisesRegex(ValueError, 'Unsafe'):
                safe_relative(Path(name))

    def test_missing_partition_metadata(self):
        v = Volume()
        v.tmd = b''
        with tempfile.TemporaryDirectory() as tmp:
            dst = Path(tmp)/'data'
            with self.assertRaisesRegex(ValueError, 'ticket/TMD'):
                extract_volume(v, len(v.data), dst, lambda *_: None, v.hash)
            self.assertFalse(dst.exists())

    def test_short_read_does_not_publish(self):
        v = Volume()
        v.data = v.data[:0x8002]
        with tempfile.TemporaryDirectory() as tmp:
            dst = Path(tmp)/'data'
            with self.assertRaisesRegex(ValueError, 'Truncated'):
                extract_volume(v, 0x10000, dst, lambda *_: None, v.hash)
            self.assertFalse(dst.exists())


if __name__ == '__main__':
    unittest.main()
