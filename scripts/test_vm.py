"""Tests for the VM tasks, on a scratch home with no virtual machine manager."""

from __future__ import annotations

import contextlib
import importlib.util
import io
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


if __name__ == "__main__":
    unittest.main()
