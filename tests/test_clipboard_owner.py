"""Exercise managed ownership with synthetic selections. No Wayland on the host."""
import importlib.util
import os
from pathlib import Path
import selectors
import subprocess
import sys
import unittest
from unittest.mock import Mock, patch

BIN = Path(__file__).resolve().parents[1] / 'bin'
OWNER = BIN / 'protonauth_clipboard.py'
spec = importlib.util.spec_from_file_location('owner_shim', OWNER)
owner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(owner)


class ClipboardOwner(unittest.TestCase):
    def test_parent_mismatch_never_execs_clipboard_command(self):
        libc = Mock()
        libc.prctl.return_value = 0
        with patch.object(sys, 'argv', [str(OWNER), '123']), patch.object(owner.ctypes, 'CDLL', return_value=libc), \
                patch.object(owner.os, 'getppid', return_value=124), patch.object(owner.os, 'execv') as execute:
            self.assertEqual(owner.main(), 1)
        execute.assert_not_called()

    def test_unavailable_parent_death_guard_fails_closed(self):
        libc = Mock()
        libc.prctl.return_value = -1
        with patch.object(sys, 'argv', [str(OWNER), '123']), patch.object(owner.ctypes, 'CDLL', return_value=libc), \
                patch.object(owner.os, 'getppid', return_value=123), patch.object(owner.os, 'execv') as execute:
            self.assertEqual(owner.main(), 1)
        execute.assert_not_called()

    def test_only_foreground_sensitive_child_is_execed(self):
        libc = Mock()
        libc.prctl.return_value = 0
        with patch.object(sys, 'argv', [str(OWNER), '123']), patch.object(owner.ctypes, 'CDLL', return_value=libc), \
                patch.object(owner.os, 'getppid', return_value=123), patch.object(owner.os, 'execv') as execute:
            owner.main()
        argpath, args = execute.call_args[0]
        self.assertEqual(argpath, '/usr/bin/wl-copy')
        self.assertIn('--foreground', args)
        self.assertIn('--sensitive', args)
        self.assertNotIn('--clear', args)
        self.assertNotIn('123', args)

    def test_kernel_ends_execed_child_when_supervisor_is_killed(self):
        # Execute a nonsecret sleeping program in place of wl-copy. Its stdout
        # pipe closes on kernel-delivered parent death, even after exec.
        loader = (
            'import sys;sys.path.insert(0,sys.argv[1]);'
            'import protonauth_clipboard as shim;shim.WL_COPY="/usr/bin/python3";'
            'original=shim.os.execv;'
            'shim.os.execv=lambda path,args: original(path,[path,"-c",'
            '"import time;print(\'shim-ready\',flush=True);time.sleep(10)"]);'
            'sys.argv=[sys.argv[0],sys.argv[2]];raise SystemExit(shim.main())'
        )
        supervisor = (
            'import subprocess,os,sys;'
            'proc=subprocess.Popen([sys.executable,"-c",sys.argv[1],sys.argv[2],str(os.getpid())]);'
            'proc.wait()'
        )
        proc = subprocess.Popen([sys.executable, '-c', supervisor, loader, str(BIN)], stdout=subprocess.PIPE)
        try:
            with selectors.DefaultSelector() as select:
                select.register(proc.stdout, selectors.EVENT_READ)
                self.assertTrue(select.select(3), 'managed child started')
                self.assertEqual(proc.stdout.readline(), b'shim-ready\n')
                proc.kill()
                proc.wait(timeout=2)
                self.assertTrue(select.select(2), 'managed child closed its pipe on supervisor death')
                self.assertEqual(proc.stdout.read(1), b'')
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=2)
            proc.stdout.close()


if __name__ == '__main__':
    unittest.main()
