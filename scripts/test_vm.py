"""Tests for the VM tasks, on a scratch home with no virtual machine manager."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import shutil
import signal
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock


SPEC = importlib.util.spec_from_file_location("vm", Path(__file__).with_name("vm.py"))
assert SPEC and SPEC.loader
vm = importlib.util.module_from_spec(SPEC)
# `dataclass` looks its module up by name.
sys.modules[SPEC.name] = vm
SPEC.loader.exec_module(vm)


class WindowsDeleteTests(unittest.TestCase):
    def test_a_deleted_guest_leaves_the_ssh_config(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            home = Path(temporary)
            documents = home / "Documents"
            for name in ("tessera-windows-gone", "tessera-windows-kept"):
                (documents / f"{name}.utm").mkdir(parents=True)
                (documents / f"{name}.utm/config.plist").touch()
            config = home / "vm-ssh.config"
            with (
                mock.patch.multiple(
                    vm,
                    CONFIG_DIR=home,
                    KNOWN_HOSTS=home / "vm-known-hosts",
                    SSH_CONFIG=config,
                    UTM_DOCUMENTS=documents,
                    WINDOWS_LEGACY_KEY=home / "legacy-key",
                    ensure_key=mock.DEFAULT,
                    install_resolver=mock.DEFAULT,
                    utm_app=mock.Mock(return_value=None),
                    utm_running=mock.Mock(return_value={}),
                    utm_state=mock.Mock(return_value="stopped"),
                ),
                mock.patch.object(vm.shutil, "which", return_value=None),
                contextlib.redirect_stdout(io.StringIO()),
            ):
                vm.write_ssh_config()
                vm.windows_delete("tessera-windows-gone")
            written = config.read_text()
        self.assertNotIn("tessera-windows-gone", written)
        self.assertIn("Host tessera-windows-kept", written)


class SSHResolverTests(unittest.TestCase):
    def test_the_copy_the_ssh_config_runs_needs_no_checkout(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            copy = Path(temporary) / "vm-resolve.py"
            shutil.copyfile(vm.__file__, copy)

            result = subprocess.run(
                [sys.executable, copy, "windows-ip", "--help"],
                capture_output=True,
                text=True,
            )

            self.assertEqual(result.returncode, 0, result.stderr)


class LinuxReleaseTests(unittest.TestCase):
    def test_a_leading_release_picks_the_guest_and_the_rest_passes_through(self) -> None:
        older, newest = vm.UBUNTUS
        for words, release, rest in (
            (["--filter", "A"], newest, ["--filter", "A"]),
            ([older, "--", "--filter", "A"], older, ["--filter", "A"]),
            (["--filter", older], newest, ["--filter", older]),
        ):
            with self.subTest(words=words):
                args = vm.parser().parse_args(["linux-test", *words])
                # The lock and the command both ask, and the release is consumed once.
                vm.linux_release(args)

                self.assertEqual(vm.linux_release(args).version, release)
                self.assertEqual(vm.guest_args(args), rest)



class LinuxStartTests(unittest.TestCase):
    """`linux_start` around a stubbed Lima."""

    def start(self, status: str, failing: str | None = None) -> list[list[str]]:
        """The commands run for a guest in `status`, where one naming `failing` fails."""
        calls: list[list[str]] = []

        def run(args: list[str], **kwargs: object) -> None:
            calls.append(args)
            if failing in args:
                raise subprocess.CalledProcessError(1, args)

        rel = vm.UBUNTUS[list(vm.UBUNTUS)[0]]
        guest = {"status": status, "param": {"ProjectDir": str(vm.ROOT)}}
        with mock.patch.multiple(vm, run=run, lima_vm=mock.Mock(return_value=guest)):
            if failing:
                with self.assertRaises(subprocess.CalledProcessError):
                    vm.linux_start("guest", rel)
            else:
                vm.linux_start("guest", rel)
        return calls

    def test_provisioning_is_told_which_release_the_guest_must_run(self) -> None:
        rel = vm.UBUNTUS[list(vm.UBUNTUS)[0]]
        provision = self.start("Stopped")[-1]
        self.assertEqual(provision[-2:], [rel.swift_version, rel.version])

    def test_a_failed_start_stops_only_a_guest_this_call_started(self) -> None:
        stop = ["limactl", "stop", "guest"]
        self.assertIn(stop, self.start("Stopped", failing="start"))
        self.assertIn(stop, self.start("Stopped", failing="provision.sh"))
        self.assertNotIn(stop, self.start("Running", failing="provision.sh"))


class SignalTests(unittest.TestCase):
    def test_a_hangup_or_termination_deletes_the_partial_base(self) -> None:
        # In a child process: the handlers redirect descriptors and outlive the call.
        script = r"""
import contextlib, os, signal, sys
from unittest import mock
sys.path.insert(0, sys.argv[1])
import vm

def run(args, **kwargs):
    with open(sys.argv[3], "a") as log:
        log.write(" ".join(args[:2]) + "\n")

vm.RELEASES = {"1": mock.Mock(macos_version="1", host_xcodes=lambda: [])}
with mock.patch.multiple(
    vm,
    run=run,
    storage=mock.Mock(),
    ca_certs=mock.Mock(return_value=()),
    require=mock.Mock(),
    vm_lock=lambda *a: contextlib.nullcontext(),
    tart_vms=mock.Mock(return_value={}),
    base_name=mock.Mock(return_value="base-test"),
    forget_host_key=mock.Mock(),
    write_ssh_config=mock.Mock(),
    tart_start=mock.Mock(),
    wait_for_ssh=mock.Mock(),
    macos_update=lambda *a: os.kill(os.getpid(), int(sys.argv[2])),
):
    os.environ["TART_HOME"] = "/nonexistent"
    sys.exit(vm.main(["macos-base", "1", "--xcode", "xcodes"]))
"""
        for signum in (signal.SIGHUP, signal.SIGTERM):
            with self.subTest(signum), tempfile.TemporaryDirectory() as temporary:
                log = Path(temporary) / "log"
                result = subprocess.run(
                    [
                        sys.executable,
                        "-c",
                        script,
                        str(Path(vm.__file__).parent),
                        str(int(signum)),
                        str(log),
                    ],
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                self.assertEqual(result.returncode, 130, result.stderr)
                self.assertIn("tart delete", log.read_text().splitlines())


class HelpTests(unittest.TestCase):
    def test_help_for_a_pass_through_task_touches_no_vm(self) -> None:
        older = list(vm.UBUNTUS)[0]
        for words in (
            ["linux-test", "--help"],
            ["linux-test", older, "-h"],
            ["linux-ssh", "--help"],
            ["macos-ssh", "guest", "--help"],
            ["windows-ssh", "-h"],
            ["windows-test", "--help"],
        ):
            with (
                self.subTest(words),
                mock.patch.multiple(
                    vm, dispatch=mock.DEFAULT, storage=mock.DEFAULT
                ) as stubs,
                contextlib.redirect_stdout(io.StringIO()) as out,
            ):
                self.assertEqual(vm.main(words), 0)
                self.assertIn("usage: vm.py " + words[0], out.getvalue())
                stubs["dispatch"].assert_not_called()
                stubs["storage"].assert_not_called()

    def test_help_after_other_words_or_a_separator_reaches_the_guest(self) -> None:
        for words in (["linux-ssh", "ls", "--help"], ["linux-test", "--", "--help"]):
            with self.subTest(words):
                self.assertFalse(vm.asks_help(vm.parser().parse_args(words)))

if __name__ == "__main__":
    unittest.main()
