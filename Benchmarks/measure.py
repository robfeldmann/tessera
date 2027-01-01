#!/usr/bin/env python3
"""Measures Tessera from outside the process, where a benchmark cannot flatter itself.

    measure.py count BENCHMARKS [PREFIX]     instructions and allocations of each benchmark
    measure.py live TESSERA [APP...]         what a running app costs: CPU, wakeups, bytes, memory
    measure.py latency TESSERA               start to first frame, and key to screen

BENCHMARKS and TESSERA are release builds of `tessera-benchmarks` and `tessera`. Each line of
the output is one JSON object. `count` needs valgrind on Linux and nothing on macOS, where it
reports no allocations. `live` and `latency` open a pseudo-terminal and no window. Neither runs on Windows.
"""

import fcntl
import json
import os
import pty
import re
import select
import signal
import statistics
import struct
import subprocess
import sys
import termios
import time

MACOS = sys.platform == "darwin"
# The two runs of a live app differ by this many seconds, which is what its cost is read from.
LIVE_SECONDS = (4, 14)
SIZE = (120, 40)


def run(command):
    done = subprocess.run(command, capture_output=True, text=True, check=False)
    if done.returncode != 0:
        sys.exit(f"{' '.join(command)} failed:\n{done.stderr}")
    return done.stderr


def number(pattern, text):
    found = re.search(pattern, text)
    if found is None:
        sys.exit(f"no {pattern!r} in:\n{text}")
    return int(found[1].replace(",", ""))


def instructions(command):
    if MACOS:
        return number(r"(\d+)\s+instructions retired", run(["/usr/bin/time", "-l", *command]))
    tool = ["valgrind", "--tool=cachegrind", "--cache-sim=no", "--cachegrind-out-file=/dev/null"]
    return number(r"I\s+refs:\s+([\d,]+)", run([*tool, *command]))


def allocations(command):
    tool = ["valgrind", "--undef-value-errors=no", "--leak-check=no"]
    return number(r"total heap usage: ([\d,]+) allocs", run([*tool, *command]))


def count(binary, prefix=""):
    """Runs each benchmark N and 2N times and reports the difference for one iteration, which
    leaves out the start of the process and the benchmark's set-up."""
    listed = subprocess.run([binary, "list"], capture_output=True, text=True, check=True)
    for line in listed.stdout.splitlines():
        name, iterations = line.split()
        if not name.startswith(prefix):
            continue
        times = int(iterations)

        def each(measure, name=name, times=times):
            few, many = (measure([binary, "count", name, str(n)]) for n in (times, 2 * times))
            return round((many - few) / times)

        result = {"name": name, "instructions": each(instructions)}
        if not MACOS:
            result["allocations"] = each(allocations)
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
    usage = stop(pid, terminal)
    return {
        "cpu": usage.ru_utime + usage.ru_stime,
        "switches": usage.ru_nvcsw,
        "bytes": size,
        "writes": writes,
        "memory": usage.ru_maxrss / (1 << 20 if MACOS else 1 << 10),
    }


def latency(binary, starts=10, keys=100):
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
        "key_p99_ms": round(answers[len(answers) * 99 // 100] * 1000, 2),
    }
    print(json.dumps(result))


def live(binary, *apps):
    for app in apps or ("counter", "live-log", "status-page"):
        short, long = (watch(binary, app, seconds) for seconds in LIVE_SECONDS)
        span = LIVE_SECONDS[1] - LIVE_SECONDS[0]

        def rate(key, short=short, long=long):
            return (long[key] - short[key]) / span

        result = {
            "app": app,
            "cpu_percent": round(rate("cpu") * 100, 2),
            "wakeups_per_second": round(rate("switches"), 1),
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
