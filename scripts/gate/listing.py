"""List the tests of a package, with the events of every test bundle in one file.

    python3 scripts/gate/listing.py tests|examples

`swift test list` runs each test bundle of a package on its own, and each writes the event
stream from the start: into a file, only the last one's events survive. A pipe keeps them
all.
"""

from __future__ import annotations

import contextlib
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from collections.abc import Iterator, Sequence
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gate  # noqa: E402


@contextlib.contextmanager
def collected(path: Path) -> Iterator[Path]:
    """A pipe to write to any number of times, all of which ends up in `path`."""
    # In the temporary folder: a network volume may refuse to open a pipe.
    with tempfile.TemporaryDirectory() as folder:
        pipe = Path(folder) / "events"
        os.mkfifo(pipe)
        with drained(pipe, path):
            yield pipe


@contextlib.contextmanager
def drained(pipe: Path, path: Path) -> Iterator[None]:
    # Opened without waiting for a writer, then made to wait for what writers send.
    reader = os.open(pipe, os.O_RDONLY | os.O_NONBLOCK)
    os.set_blocking(reader, True)
    # Held open, so that the reader sees no end between one writer and the next.
    keeper = os.open(pipe, os.O_WRONLY)

    def drain() -> None:
        with os.fdopen(reader, "rb") as source, path.open("wb") as sink:
            shutil.copyfileobj(source, sink)

    thread = threading.Thread(target=drain)
    thread.start()
    try:
        yield
    finally:
        os.close(keeper)
        thread.join()


def main(arguments: Sequence[str]) -> int:
    (package,) = arguments
    gate.OUT.mkdir(parents=True, exist_ok=True)
    name = f"list/{package}"
    with collected(gate.OUT / f"{gate.file_stem(name)}.jsonl") as pipe:
        command = gate.swift(package, "test", "list", "--skip-build", "--ignore-lock")
        events = ("--event-stream-output-path", str(pipe), "--event-stream-version", "0")
        return subprocess.run([*command, *events], check=False).returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
