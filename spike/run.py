#!/usr/bin/env python3
"""Run spike/shell.qml inside libdux-qt-runtime."""
import ctypes, os, signal, sys
here = os.path.dirname(os.path.abspath(__file__))
os.environ["DCAM_OUT"] = os.path.join(here, "out")
signal.signal(signal.SIGINT, signal.SIG_DFL)
signal.signal(signal.SIGTERM, signal.SIG_DFL)
log = os.open(os.path.join(here, "out", "run.log"), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
os.dup2(log, 1); os.dup2(log, 2)
with open(os.path.join(here, "out", "pid"), "w") as f:
    f.write(str(os.getpid()))
lib = ctypes.CDLL("libdux-qt-runtime.so.0")
args = [b"dcam-spike", b"-p", os.path.join(here, "shell.qml").encode()]
sys.exit(lib.dqr_main(len(args), (ctypes.c_char_p * (len(args) + 1))(*args, None)))
