#!/usr/bin/python3
"""Exec one sensitive Wayland selection with a kernel-enforced owner lifetime."""
from __future__ import annotations

import ctypes
import os
import signal
import sys

WL_COPY = "/usr/bin/wl-copy"
PR_SET_PDEATHSIG = 1


def main() -> int:
    try:
        if len(sys.argv) != 2 or not sys.platform.startswith("linux"):
            return 1
        parent = int(sys.argv[1])
        if parent <= 1:
            return 1
        libc = ctypes.CDLL(None, use_errno=True)
        # Arm before validating the parent again, including a parent that died
        # during interpreter startup. exec keeps this guard and the same pid.
        if libc.prctl(PR_SET_PDEATHSIG, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != parent:
            return 1
        os.execv(WL_COPY, [WL_COPY, "--foreground", "--sensitive", "--type", "text/plain;charset=utf-8"])
    except (OSError, ValueError, AttributeError):
        return 1
    return 1


if __name__ == "__main__":
    sys.exit(main())
