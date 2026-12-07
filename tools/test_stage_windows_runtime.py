import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch, Mock

from stage_windows_runtime import plan, publish, imports


class RuntimeStageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.build, self.runtime, self.system = (self.root / p for p in ('build', 'runtime', 'system'))
        for p in (self.build, self.runtime, self.system):
            p.mkdir()
        for name in ('nitro.exe', 'nitro-pad-capture.exe'):
            (self.build / name).write_bytes(b'exe')
        for name in ('SDL3.dll', 'libc++.dll', 'libunwind.dll'):
            (self.runtime / name).write_bytes(name.encode())
        (self.system / 'KERNEL32.dll').write_bytes(b'system')
        self.deps = {
            'nitro.exe': ['SDL3.dll', 'libc++.dll', 'KERNEL32.dll'],
            'nitro-pad-capture.exe': ['sdl3.DLL', 'api-ms-win-test.dll'],
            'SDL3.dll': ['KERNEL32.dll'],
            'libc++.dll': ['libunwind.dll'],
            'libunwind.dll': ['KERNEL32.dll', 'libc++.dll'],
        }

    def sources(self):
        return plan(self.build, self.runtime, self.system,
                    lambda p: self.deps[p.name])

    def test_transitive_unique_non_system(self):
        self.assertEqual([p.name for p in self.sources()],
                         ['libc++.dll', 'libunwind.dll', 'SDL3.dll'])
        for p in self.sources():
            publish(p, self.build)
        self.assertEqual(self.sources(), [])
        self.assertFalse((self.build / 'KERNEL32.dll').exists())
        self.assertEqual((self.build / 'SDL3.dll').read_bytes(), b'SDL3.dll')

    def test_missing_and_invalid(self):
        (self.runtime / 'libunwind.dll').unlink()
        with self.assertRaisesRegex(ValueError, 'Unresolved dependency'):
            self.sources()
        self.assertFalse((self.build / 'SDL3.dll').exists())
        self.deps['nitro.exe'] = ['../bad.dll']
        with self.assertRaisesRegex(ValueError, 'Invalid import'):
            self.sources()

    def test_never_overwrite(self):
        dest = self.build / 'SDL3.dll'
        dest.write_bytes(b'owner')
        with self.assertRaises(FileExistsError):
            publish(self.runtime / 'SDL3.dll', self.build)
        self.assertEqual(dest.read_bytes(), b'owner')

    @patch('stage_windows_runtime.subprocess.run')
    def test_llvm_imports(self, run):
        run.return_value = Mock(stdout='Import Table:\n  DLL Name: SDL3.dll\n  DLL Name: KERNEL32.dll\n')
        self.assertEqual(imports('objdump', 'nitro.exe'), ['SDL3.dll', 'KERNEL32.dll'])
        run.return_value = Mock(stdout='unrecognized')
        with self.assertRaises(ValueError):
            imports('objdump', 'nitro.exe')


if __name__ == '__main__':
    unittest.main()
