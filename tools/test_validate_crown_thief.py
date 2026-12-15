#!/usr/bin/env python3
"""Test the validation runner without Godot or the original game assets."""
import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

import validate_crown_thief as runner


class ValidationRunnerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.logs = self.root / "logs"
        self.logs.mkdir()
        scenes = self.root / "scenes" / "tests"
        scenes.mkdir(parents=True)
        for name, _, _ in runner.PROBES:
            (scenes / (name + ".tscn")).touch()
        root_patch = patch.object(runner, "ROOT", self.root)
        root_patch.start()
        self.addCleanup(root_patch.stop)

    def check(self, source, marker="[Fixture] PASS", timeout=5):
        with contextlib.redirect_stdout(io.StringIO()):
            return runner.run_check("fixture", [sys.executable, "-c", source],
                                    marker, timeout, self.logs)

    def test_exact_marker(self):
        self.assertTrue(self.check("print('[Fixture] PASS')")["ok"])
        self.assertFalse(self.check("print('[Fixture] PASSED')")["ok"])
        self.assertFalse(self.check("print('no marker')")["ok"])

    def test_exit_code_and_script_errors_override_marker(self):
        result = self.check("print('[Fixture] PASS'); raise SystemExit(7)")
        self.assertEqual(result["exit_code"], 7)
        self.assertFalse(result["ok"])
        for error in ("SCRIPT ERROR:", "Parse Error:", "Failed to load script", "Shader compilation failed"):
            with self.subTest(error=error):
                result = self.check(f"print('[Fixture] PASS'); print({error!r})")
                self.assertFalse(result["ok"])
                self.assertIn("script or shader", result["reason"])
        self.assertIn("Shader compilation failed", (self.logs / "fixture.log").read_text())

    def test_missing_executable(self):
        with contextlib.redirect_stdout(io.StringIO()):
            result = runner.run_check("missing", [str(self.root / "missing-engine")], "", 5, self.logs)
        self.assertFalse(result["ok"])
        self.assertIn("launch failed", result["reason"])

    def test_timeout(self):
        result = self.check("import time; time.sleep(20)", timeout=0.2)
        self.assertFalse(result["ok"])
        self.assertIn("timeout", result["reason"])

    @unittest.skipIf(os.name == "nt", "POSIX process-group check; Windows uses taskkill")
    def test_stop_process_tree_reaps_children(self):
        ready = self.root / "child-ready"
        child = f"import pathlib,time; pathlib.Path({str(ready)!r}).touch(); time.sleep(30)"
        parent = f"import subprocess,sys,time; subprocess.Popen([sys.executable,'-c',{child!r}]); time.sleep(30)"
        process = subprocess.Popen([sys.executable, "-c", parent],
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   start_new_session=True)
        try:
            deadline = time.monotonic() + 10
            while not ready.exists() and time.monotonic() < deadline:
                time.sleep(0.05)
            self.assertTrue(ready.exists(), "child must have started before stopping the tree")
            runner.stop_process_tree(process)
            # The child inherits stdout. EOF proves no surviving child
            # is still holding the pipe open after stopping the group.
            process.communicate(timeout=3)
            self.assertIsNotNone(process.returncode)
        finally:
            runner.stop_process_tree(process)
            process.stdout.close()

    def invoke(self, options, failing=()):
        calls = []
        def fake_check(name, command, marker, timeout, directory, env=None):
            calls.append((name, command))
            # The subprocess behavior is covered separately above. Here we
            # isolate scheduling and summaries from process startup latency.
            ok = name not in failing
            log = directory / (name + ".log")
            log.write_text(marker if ok else "fixture failure", encoding="utf-8")
            return {"name": name, "ok": ok, "exit_code": 0 if ok else 1,
                    "seconds": 0.0, "reason": "" if ok else "fixture failure", "log": log.name}
        args = ["validate", "--godot", sys.executable, "--log-dir", str(self.logs), *options]
        with patch.object(sys, "argv", args), patch.object(runner, "run_check", side_effect=fake_check), contextlib.redirect_stdout(io.StringIO()):
            code = runner.main()
        summary = json.loads((self.logs / "summary.json").read_text())
        return code, summary, calls

    def test_smoke_and_full(self):
        for scope, count in (("smoke", 3), ("full", 24)):
            with self.subTest(scope=scope):
                code, summary, calls = self.invoke(["--suite", scope])
                self.assertEqual(code, 0)
                self.assertEqual(summary["status"], "PASS")
                self.assertEqual(summary["completed_probes"], count)
                self.assertEqual(len(calls), count + 2)
                self.assertEqual(len(summary["selected_probes"]), count)
                for name, command in calls[2:]:
                    if name == "crown_landscape_probe":
                        self.assertIn("gl_compatibility", command)
                        self.assertNotIn("--headless", command)
                    else:
                        self.assertIn("--headless", command)

    def test_custom_selection_is_unique(self):
        names = [runner.PROBES[0][0], runner.PROBES[2][0]]
        code, summary, calls = self.invoke(["--probe", names[1], "--probe", names[0], "--probe", names[1]])
        self.assertEqual(code, 0)
        self.assertEqual(summary["suite"], "custom")
        self.assertEqual(summary["selected_probes"], names)
        self.assertEqual([name for name, _ in calls[2:]], names)

    def test_fail_fast_and_keep_going(self):
        failing = [runner.PROBES[0][0]]
        for options, count in (([], 1), (["--keep-going"], 3)):
            code, summary, _ = self.invoke(options, failing)
            self.assertEqual(code, 1)
            self.assertEqual(summary["status"], "FAIL")
            self.assertEqual(summary["completed_probes"], count)
            self.assertFalse(summary["checks"][2]["ok"])

    def test_import_failure_blocks_all_probes(self):
        code, summary, calls = self.invoke([], ["import"])
        self.assertEqual(code, 1)
        self.assertEqual(summary["completed_probes"], 0)
        self.assertEqual(len(calls), 2)

    def test_skip_import_requires_imported_resources(self):
        with patch.object(sys, "argv", ["validate", "--godot", sys.executable, "--skip-import"]), contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as error:
            runner.main()
        self.assertEqual(error.exception.code, 2)
        (self.root / ".godot" / "imported").mkdir(parents=True)
        code, summary, calls = self.invoke(["--skip-import"])
        self.assertEqual(code, 0)
        self.assertTrue(summary["skip_import"])
        self.assertNotIn("import", [name for name, _ in calls])


if __name__ == "__main__":
    unittest.main()
