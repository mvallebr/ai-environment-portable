#!/usr/bin/env python3
"""Tests for scripts/browser-relay-repair.sh.

The script is exercised against a temporary HOME with stubbed flatpak,
pgrep, ss and systemctl binaries, plus a real short-lived process standing in
for the native host so the /proc cmdline check is genuine.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/browser-relay-repair.sh"

FAKE_OMP = """#!/bin/sh
echo "omp/{version}"
"""

FLATPAK_STUB = """#!/usr/bin/env bash
echo "$*" >> "$STUB_STATE/flatpak.calls"
case "$1" in
  info)
    if [[ "${2:-}" == "--show-permissions" ]]; then
      echo "[Context]"
      cat "$STUB_STATE/fs" 2>/dev/null || echo "filesystems="
      exit 0
    fi
    [[ "${2:-}" == "$STUB_APP" ]]
    ;;
  override)
    for arg in "$@"; do
      case "$arg" in
        --filesystem=*)
          entry="${arg#--filesystem=}"
          current="$(sed -n 's/^filesystems=//p' "$STUB_STATE/fs" 2>/dev/null || true)"
          if [[ -n "$current" ]]; then
            printf 'filesystems=%s;%s\\n' "$current" "$entry" > "$STUB_STATE/fs"
          else
            printf 'filesystems=%s\\n' "$entry" > "$STUB_STATE/fs"
          fi
          ;;
      esac
    done
    ;;
esac
"""

PGREP_STUB = """#!/usr/bin/env bash
cat "$STUB_STATE/pgrep.out" 2>/dev/null || true
"""

SS_STUB = """#!/usr/bin/env bash
cat "$STUB_STATE/ss.out" 2>/dev/null || true
"""

SYSTEMCTL_STUB = """#!/usr/bin/env bash
echo "$*" >> "$STUB_STATE/systemctl.calls"
case "$1" in
  --user)
    case "$2" in
      show-environment) exit 0 ;;
      list-units|is-active) exit 0 ;;
    esac
    ;;
esac
exit 0
"""


class RepairScriptTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="relay-repair-test-"))
        self.home = self.tmp / "home"
        self.stub = self.tmp / "stub"
        self.state = self.tmp / "state"
        self.home.mkdir()
        self.stub.mkdir()
        self.state.mkdir()
        self.env = {
            "HOME": str(self.home),
            "PATH": f"{self.stub}:/usr/bin:/bin",
            "STUB_STATE": str(self.state),
            "STUB_APP": "com.google.Chrome",
            "XDG_CONFIG_HOME": str(self.tmp / "config"),
            "LANG": "C.UTF-8",
        }
        self.write_stub("flatpak", FLATPAK_STUB)
        self.write_stub("pgrep", PGREP_STUB)
        self.write_stub("ss", SS_STUB)
        self.write_stub("systemctl", SYSTEMCTL_STUB)
        (self.state / "fs").write_text("filesystems=/tmp/other:ro\n", encoding="utf-8")
        (self.state / "pgrep.out").write_text("", encoding="utf-8")
        (self.state / "ss.out").write_text("", encoding="utf-8")
        self.relay = self.home / ".omp/browser-relay"
        (self.relay / "extension").mkdir(parents=True)
        (self.relay / "endpoints").mkdir(parents=True)
        (self.relay / "extension/manifest.json").write_text(
            json.dumps({"version_name": "19.9.2"}), encoding="utf-8"
        )
        self.tern_root = self.home / ".local/share/tern/omp"
        (self.tern_root / "versions").mkdir(parents=True)
        (self.tern_root / "bin").mkdir(parents=True)
        self.make_omp(self.tern_root / "versions/19.9.2", "19.9.2")
        (self.tern_root / "bin/omp").symlink_to("../versions/19.9.2")
        self.procs: list[subprocess.Popen] = []

    def tearDown(self) -> None:
        for proc in self.procs:
            proc.terminate()
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()
        shutil.rmtree(self.tmp, ignore_errors=True)

    def write_stub(self, name: str, content: str) -> None:
        path = self.stub / name
        path.write_text(content, encoding="utf-8")
        path.chmod(0o755)

    def make_omp(self, path: Path, version: str) -> None:
        path.write_text(FAKE_OMP.format(version=version), encoding="utf-8")
        path.chmod(0o755)

    def write_wrapper_to_tern(self) -> None:
        wrapper = self.relay / "native-host"
        wrapper.write_text(
            "#!/bin/sh\nexport PI_CONFIG_DIR='.omp'\n"
            f"exec '{self.tern_root}/bin/omp' 'browser-relay' 'native-host'\n",
            encoding="utf-8",
        )
        wrapper.chmod(0o700)

    def run_script(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            ["bash", str(SCRIPT), *args],
            env=self.env,
            text=True,
            capture_output=True,
            check=False,
        )

    def start_fake_host(self, port: int) -> int:
        proc = subprocess.Popen(
            [sys.executable, "-c", "import time; time.sleep(120)", "browser-relay", "native-host"]
        )
        self.procs.append(proc)
        (self.state / "pgrep.out").write_text(f"{proc.pid}\n", encoding="utf-8")
        (self.state / "ss.out").write_text(
            'LISTEN 0 512 127.0.0.1:%d 0.0.0.0:* '
            'users:(("omp",pid=%d,fd=12))\n' % (port, proc.pid),
            encoding="utf-8",
        )
        return proc.pid

    def test_repairs_wrapper_launcher_and_flatpak_override(self) -> None:
        self.write_wrapper_to_tern()
        result = self.run_script()
        self.assertEqual(result.returncode, 4, result.stderr)
        wrapper = (self.relay / "native-host").read_text(encoding="utf-8")
        self.assertIn(f"exec '{self.relay}/omp' 'browser-relay' 'native-host'", wrapper)
        self.assertEqual(os.stat(self.relay / "omp").st_ino,
                         os.stat(self.tern_root / "versions/19.9.2").st_ino)
        fs = (self.state / "fs").read_text(encoding="utf-8")
        self.assertIn(f"filesystems=", fs)
        self.assertIn(f"{self.tern_root}:ro", fs)
        self.assertIn(str(self.relay), fs)
        calls = (self.state / "flatpak.calls").read_text(encoding="utf-8")
        override_calls = [line for line in calls.splitlines() if line.startswith("override")]
        self.assertEqual(len(override_calls), 2, override_calls)
        # Second run is a no-op: no new override calls.
        second = self.run_script()
        self.assertEqual(second.returncode, 4)
        calls2 = (self.state / "flatpak.calls").read_text(encoding="utf-8")
        self.assertEqual(len([l for l in calls2.splitlines() if l.startswith("override")]), 2)

    def test_publishes_host_endpoint_and_prunes_stale_files(self) -> None:
        self.write_wrapper_to_tern()
        pid = self.start_fake_host(43703)
        endpoints = self.relay / "endpoints"
        (endpoints / "397672-43703").write_text("", encoding="utf-8")  # namespace pid
        (endpoints / "111111-5555").write_text("111111-5555", encoding="utf-8")
        (endpoints / "keep-me").write_text("note", encoding="utf-8")
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        live = endpoints / f"{pid}-43703"
        self.assertTrue(live.is_file())
        self.assertEqual(live.read_text(encoding="utf-8"), f"{pid}-43703")
        self.assertFalse((endpoints / "397672-43703").exists())
        self.assertFalse((endpoints / "111111-5555").exists())
        self.assertTrue((endpoints / "keep-me").exists())

    def test_dry_run_changes_nothing(self) -> None:
        self.write_wrapper_to_tern()
        before_wrapper = (self.relay / "native-host").read_text(encoding="utf-8")
        pid = self.start_fake_host(43703)
        result = self.run_script("--dry-run")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.relay / "native-host").read_text(encoding="utf-8"), before_wrapper)
        self.assertFalse((self.relay / "omp").exists())
        self.assertFalse((self.relay / "endpoints" / f"{pid}-43703").exists())
        self.assertNotIn("override", (self.state / "flatpak.calls").read_text(encoding="utf-8"))

    def test_quiet_without_host_is_silent_and_zero(self) -> None:
        self.write_wrapper_to_tern()
        result = self.run_script("--quiet")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "")

    def test_quiet_without_omp_or_host_exits_zero_silently(self) -> None:
        shutil.rmtree(self.tern_root)
        shutil.rmtree(self.relay)
        result = self.run_script("--quiet")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr, "")
        self.assertFalse(self.relay.exists())

    def test_without_omp_or_host_reports_and_exits_four(self) -> None:
        shutil.rmtree(self.tern_root)
        shutil.rmtree(self.relay)
        result = self.run_script()
        self.assertEqual(result.returncode, 4)
        self.assertIn("no executable omp binary found", result.stderr)
        self.assertFalse(self.relay.exists())

    def test_endpoint_write_is_atomic_replacement(self) -> None:
        self.write_wrapper_to_tern()
        pid = self.start_fake_host(43703)
        endpoint = self.relay / "endpoints" / f"{pid}-43703"
        endpoint.write_text("stale-content", encoding="utf-8")
        before = os.stat(endpoint).st_ino
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(endpoint.read_text(encoding="utf-8"), f"{pid}-43703")
        self.assertNotEqual(os.stat(endpoint).st_ino, before)
        leftovers = [p for p in (self.relay / "endpoints").iterdir() if ".tmp." in p.name]
        self.assertEqual(leftovers, [])

    def test_prefers_binary_matching_extension_version(self) -> None:
        self.write_wrapper_to_tern()
        self.make_omp(self.tern_root / "versions/19.9.3", "19.9.3")
        (self.tern_root / "bin/omp").unlink()
        (self.tern_root / "bin/omp").symlink_to("../versions/19.9.3")
        (self.relay / "extension/manifest.json").write_text(
            json.dumps({"version_name": "19.9.3"}), encoding="utf-8"
        )
        result = self.run_script()
        self.assertEqual(result.returncode, 4, result.stderr)
        self.assertEqual(os.stat(self.relay / "omp").st_ino,
                         os.stat(self.tern_root / "versions/19.9.3").st_ino)

    def test_install_and_uninstall_timer(self) -> None:
        result = self.run_script("--install-timer")
        self.assertEqual(result.returncode, 0, result.stderr)
        unit_dir = Path(self.env["XDG_CONFIG_HOME"]) / "systemd/user"
        service = (unit_dir / "omp-browser-relay-repair.service").read_text(encoding="utf-8")
        timer = (unit_dir / "omp-browser-relay-repair.timer").read_text(encoding="utf-8")
        self.assertIn("--quiet", service)
        self.assertIn("OnUnitActiveSec=30s", timer)
        systemctl_calls = (self.state / "systemctl.calls").read_text(encoding="utf-8")
        self.assertIn("--user enable --now omp-browser-relay-repair.timer", systemctl_calls)
        calls_before_dry = systemctl_calls
        dry = self.run_script("--uninstall-timer", "--dry-run")
        self.assertEqual(dry.returncode, 0, dry.stderr)
        self.assertIn("Would disable and remove", dry.stdout)
        self.assertTrue((unit_dir / "omp-browser-relay-repair.service").exists())
        self.assertTrue((unit_dir / "omp-browser-relay-repair.timer").exists())
        self.assertEqual((self.state / "systemctl.calls").read_text(encoding="utf-8"),
                         calls_before_dry)
        result = self.run_script("--uninstall-timer")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((unit_dir / "omp-browser-relay-repair.service").exists())
        self.assertFalse((unit_dir / "omp-browser-relay-repair.timer").exists())
        self.assertIn("--user disable --now omp-browser-relay-repair.timer",
                      (self.state / "systemctl.calls").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
