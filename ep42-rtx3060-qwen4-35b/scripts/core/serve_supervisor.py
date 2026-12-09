"""Strata owner-pipe supervisor.

Strata serve supports `--owner-fd 0`: stdin is the read end of an inherited
anonymous pipe. Closing the write end turns EOF into a graceful Ctrl+C drain/exit
without requiring an attached console window.
"""

import os
import subprocess
import sys
import time

if len(sys.argv) != 9:
    sys.exit(64)
strata_cmd, run_cfg, host, port, ready_file, out_log, err_log, stop_flag = sys.argv[1:9]

read_fd, write_fd = os.pipe()
os.set_inheritable(read_fd, True)
out = open(out_log, "ab", buffering=0)
err = open(err_log, "ab", buffering=0)
control_root = os.path.dirname(os.path.dirname(os.path.abspath(strata_cmd)))
args = [
    sys.executable, "-m", "serve.server",
    "--engine", "strata",
    "--config", run_cfg,
    "--host", host,
    "--port", str(port),
    "--ready-file", ready_file,
    "--shutdown-timeout", "30",
    "--owner-fd", "0",
]
proc = subprocess.Popen(
    args,
    stdin=read_fd,
    stdout=out,
    stderr=err,
    cwd=control_root,
    env={**os.environ, "STRATA_OWNER_ATTEST_KEY": os.urandom(32).hex()},
    creationflags=0x08000000,  # CREATE_NO_WINDOW
)
os.close(read_fd)
try:
    while proc.poll() is None:
        if os.path.exists(stop_flag):
            break
        time.sleep(0.4)
    if proc.poll() is None:
        os.close(write_fd)
        write_fd = -1
        deadline = time.time() + 90
        while proc.poll() is None and time.time() < deadline:
            time.sleep(0.5)
        if proc.poll() is None:
            subprocess.run(
                ["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
finally:
    if write_fd >= 0:
        try:
            os.close(write_fd)
        except OSError:
            pass
    out.close()
    err.close()
sys.exit(proc.wait())
