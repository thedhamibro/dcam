#!/usr/bin/env python3
"""Check that creating qml6glsink first makes its QML type importable in dux-qt-runtime (no camera)."""
import ctypes, os, signal, sys
signal.signal(signal.SIGTERM, signal.SIG_DFL)
gst = ctypes.CDLL("libgstreamer-1.0.so.0")
gst.gst_init(None, None)
gst.gst_element_factory_make.restype = ctypes.c_void_p
print("sink created", bool(gst.gst_element_factory_make(b"qml6glsink", None)), flush=True)
lib = ctypes.CDLL("libdux-qt-runtime.so.0")
qml = os.path.join(os.path.dirname(os.path.abspath(__file__)), "gst_qml_check.qml").encode()
args = [b"dcam-check", b"-p", qml]
sys.exit(lib.dqr_main(3, (ctypes.c_char_p * 4)(*args, None)))
