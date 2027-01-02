#!/usr/bin/env python3
"""Measures Tessera from outside its process, which a benchmark cannot do.

    measure.py count COUNT [PREFIX...]       instructions and allocations of each benchmark
    measure.py live TESSERA [APP...]         what a running app costs: CPU, wakeups, bytes, memory
    measure.py latency TESSERA               start to first frame, and key to screen

COUNT and TESSERA are release builds of `tessera-count` and `tessera`. Each line of
the output is one JSON object. `count` needs valgrind, so it runs on Linux alone, and its
counts repeat to about 0.2%, or 1% in the longer scroll rows. The others open a
pseudo-terminal and no window, and do not run on Windows.
"""

import ctypes
import fcntl
import json
import os
import pty
import re
import select
import shutil
import signal
import statistics
import struct
import subprocess
import sys
import termios
import time
from concurrent.futures import ThreadPoolExecutor

MACOS = sys.platform == "darwin"
# The two runs of a live app differ by this many seconds, which is what its cost is read from.
LIVE_SECONDS = (4, 14)
SIZE = (120, 40)


# Valgrind counts a `rep stosb` once for each byte, so memory is cleared in another way.
COUNTED = {"GLIBC_TUNABLES": "glibc.cpu.x86_rep_stosb_threshold=1000000000"}
INSTRUCTIONS = (
    ["--tool=cachegrind", "--cache-sim=no", "--cachegrind-out-file=/dev/null"],
    r"I\s+refs:\s+([\d,]+)",
)
ALLOCATIONS = (
    ["--undef-value-errors=no", "--leak-check=no"],
    r"total heap usage: ([\d,]+) allocs",
)


def total(binary, name, rounds, options, pattern):
    done = subprocess.run(
        ["valgrind", *options, binary, name, str(rounds)],
        capture_output=True,
        text=True,
        check=False,
        env={**os.environ, **COUNTED},
    )
    found = re.search(pattern, done.stderr)
    if done.returncode != 0 or found is None:
        sys.exit(f"{name} did not run:\n{done.stderr}")
    return int(found[1].replace(",", ""))


def names_in(binary, prefixes):
    listed = subprocess.run([binary], capture_output=True, text=True, check=True).stdout
    return [name for name in listed.split() if name.startswith(prefixes or "")]


def count(binary, *prefixes):
    """Runs each benchmark for 4 rounds and for 8 and prints the difference for one round,
    which leaves out the start of the process and the set-up."""
    if shutil.which("valgrind") is None:
        sys.exit("measure.py count needs valgrind, which runs on Linux.")
    names = names_in(binary, prefixes)
    with ThreadPoolExecutor(os.cpu_count()) as pool:

        def each(name, what):
            few, many = (pool.submit(total, binary, name, rounds, *what) for rounds in (4, 8))
            return lambda: round((many.result() - few.result()) / 4)

        counts = [(name, each(name, INSTRUCTIONS), each(name, ALLOCATIONS)) for name in names]
        for name, instructions, allocations in counts:
            result = {
                "name": name,
                "instructions": instructions(),
                "allocations": allocations(),
            }
            print(json.dumps(result), flush=True)


def launch(binary, app):
    pid, terminal = pty.fork()
    if pid == 0:
        os.environ.update(TERM="xterm-256color", COLORTERM="truecolor")
        os.execv(binary, [binary, "launch", app])
    fcntl.ioctl(terminal, termios.TIOCSWINSZ, struct.pack("HHHH", SIZE[1], SIZE[0], 0, 0))
    return pid, terminal


def read(terminal, seconds):
    """What the app writes next, or nothing when `seconds` pass first."""
    if not select.select([terminal], [], [], max(0, seconds))[0]:
        return b""
    try:
        output = os.read(terminal, 1 << 16)
    except OSError:
        sys.exit("the app ended early")
    # The answer to "what are you", which the app waits up to a second for.
    if b"\x1b[c" in output:
        os.write(terminal, b"\x1b[?62;22c")
    return output


class ProcessUsage(ctypes.Structure):
    """The start of macOS's `rusage_info_v0`, which `proc_pid_rusage` fills."""

    _fields_ = [
        ("uuid", ctypes.c_uint8 * 16),
        ("user_time", ctypes.c_uint64),
        ("system_time", ctypes.c_uint64),
        ("package_idle_wakeups", ctypes.c_uint64),
        ("interrupt_wakeups", ctypes.c_uint64),
        ("rest", ctypes.c_uint64 * 6),
    ]


def wakeups(pid):
    """The wakeups of a running process so far, as macOS counts them: how often an
    interrupt woke one of its threads, and how many of those woke the processor itself
    from idle. Linux counts neither."""
    if not MACOS:
        return {}
    usage = ProcessUsage()
    if ctypes.CDLL(None, use_errno=True).proc_pid_rusage(pid, 0, ctypes.byref(usage)):
        sys.exit(f"proc_pid_rusage failed: {os.strerror(ctypes.get_errno())}")
    return {
        "interrupt_wakeups": usage.interrupt_wakeups,
        "package_idle_wakeups": usage.package_idle_wakeups,
    }


def stop(pid, terminal):
    os.kill(pid, signal.SIGKILL)
    _, _, usage = os.wait4(pid, 0)
    os.close(terminal)
    return usage


def watch(binary, app, seconds):
    """Runs `app` for `seconds` and returns its resource use and output."""
    pid, terminal = launch(binary, app)
    deadline = time.monotonic() + seconds
    size = writes = 0
    while (left := deadline - time.monotonic()) > 0:
        output = read(terminal, left)
        size += len(output)
        writes += bool(output)
    woken = wakeups(pid)
    usage = stop(pid, terminal)
    # Linux's measure of waking is how often a thread gave up the processor to wait.
    return {
        **(woken if MACOS else {"voluntary_switches": usage.ru_nvcsw}),
        "cpu": usage.ru_utime + usage.ru_stime,
        "bytes": size,
        "writes": writes,
        "memory": usage.ru_maxrss / (1 << 20 if MACOS else 1 << 10),
    }


def latency(binary, starts=10, keys=1_000):
    """Times `counter`, whose every `+` changes its screen."""
    first_frames = []
    answers = []
    for start in range(starts):
        began = time.monotonic()
        pid, terminal = launch(binary, "counter")
        seen = b""
        while b"Counter" not in seen:
            seen += read(terminal, 5)
            if time.monotonic() - began > 5:
                sys.exit("counter drew nothing in 5 seconds")
        first_frames.append(time.monotonic() - began)
        for _ in range(keys if start == 0 else 0):
            while read(terminal, 0.03):
                pass
            sent = time.monotonic()
            os.write(terminal, b"+")
            if not read(terminal, 1):
                sys.exit("counter did not answer a key")
            answers.append(time.monotonic() - sent)
        stop(pid, terminal)
    answers.sort()
    result = {
        "first_frame_ms": round(statistics.median(first_frames) * 1000, 1),
        "key_median_ms": round(statistics.median(answers) * 1000, 2),
        # The nearest rank: 99 in 100 keys are answered at least this fast.
        "key_p99_ms": round(answers[(len(answers) * 99 - 1) // 100] * 1000, 2),
    }
    print(json.dumps(result))


def live(binary, *apps):
    for app in apps or ("counter", "status-page", "aquarium"):
        short, long = (watch(binary, app, seconds) for seconds in LIVE_SECONDS)
        span = LIVE_SECONDS[1] - LIVE_SECONDS[0]

        def rate(key, short=short, long=long):
            return (long[key] - short[key]) / span

        result = {
            "app": app,
            "cpu_percent": round(rate("cpu") * 100, 2),
            **{
                f"{key}_per_second": round(rate(key), 1)
                for key in long
                if key.endswith(("wakeups", "switches"))
            },
            "bytes_per_second": round(rate("bytes")),
            "writes_per_second": round(rate("writes"), 1),
            "peak_memory_mb": round(long["memory"], 1),
        }
        print(json.dumps(result), flush=True)


if __name__ == "__main__":
    commands = {"count": count, "live": live, "latency": latency}
    if len(sys.argv) < 3 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    commands[sys.argv[1]](os.path.abspath(sys.argv[2]), *sys.argv[3:])
