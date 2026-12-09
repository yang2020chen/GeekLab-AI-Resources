import ctypes
import sys
import time

if len(sys.argv) < 2:
    sys.exit(64)
try:
    pid = int(sys.argv[1])
    event = int(sys.argv[2]) if len(sys.argv) > 2 else 0
except ValueError:
    sys.exit(64)

k = ctypes.WinDLL("kernel32", use_last_error=True)
k.FreeConsole()
if not k.AttachConsole(pid):
    print("attach-failed err=%d" % ctypes.get_last_error())
    sys.exit(2)
k.SetConsoleCtrlHandler(None, True)
ok = k.GenerateConsoleCtrlEvent(event, 0)
err = ctypes.get_last_error()
time.sleep(0.8)
k.FreeConsole()
print("event=%d ok=%d err=%d" % (event, 1 if ok else 0, err))
sys.exit(0 if ok else 3)
