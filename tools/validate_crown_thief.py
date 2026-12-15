#!/usr/bin/env python3
"""Run the same Godot probes on Windows or GitHub Actions; retain logs."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
ERROR_PATTERN = re.compile(r"SCRIPT ERROR:|Parse Error:|Failed to load script|Shader compilation failed")
PROBES = [
    ("crown_navigation_probe", "[Crown Navigation] PASS", False),
    ("crown_combat_index_probe", "[Crown Combat Index] PASS", False),
    ("crown_benchmark_probe", "[Crown Benchmark] PASS", False),
    ("crown_art_probe", "[Crown Art] PASS", False),
    ("crown_units_probe", "[Crown Units] PASS", False),
    ("crown_nature_probe", "[Crown Nature] PASS", False),
    ("crown_landscape_probe", "[Crown Landscape] PASS", True),
    ("crown_workyard_probe", "[Crown Workyard] PASS", False),
    ("crown_fortifications_probe", "[Crown Fortifications] PASS", False),
    ("crown_barriers_probe", "[Crown Barriers] PASS", False),
    ("crown_siege_probe", "[Crown Siege] PASS", False),
    ("crown_siege_ai_probe", "[Crown Siege AI] PASS", False),
    ("crown_defense_ai_probe", "[Crown Defense AI] PASS", False),
    ("crown_guard_ai_probe", "[Crown Guard AI] PASS", False),
    ("crown_formation_ai_probe", "[Crown Formation AI] PASS", False),
    ("crown_battle_ai_probe", "[Crown Battle AI] PASS", False),
    ("crown_recovery_ai_probe", "[Crown Recovery AI] PASS", False),
    ("crown_economy_ai_probe", "[Crown Economy AI] PASS", False),
    ("crown_economy_hud_probe", "[Crown Economy HUD] PASS", False),
    ("crown_military_hud_probe", "[Crown Military HUD] PASS", False),
    ("crown_order_indicators_probe", "[Crown Order Indicators] PASS", False),
    ("crown_visual_budget_probe", "[Crown Visual Budget] PASS", False),
    ("crown_graphics_settings_probe", "[Crown Graphics Settings] PASS", False),
    ("crown_performance_monitor_probe", "[Crown Performance Monitor] PASS", False),
]
SMOKE_COUNT = 3


def engine_path(requested):
    if requested:
        path = Path(requested).expanduser()
        if path.is_file():
            return str(path.resolve())
        resolved = shutil.which(requested)
        if resolved:
            return resolved
        raise FileNotFoundError(requested)
    for name in ("godot_console.exe", "Godot_v4.6.2-stable_win64_console.exe", "godot4", "godot"):
        resolved = shutil.which(name)
        if resolved:
            return resolved
    raise FileNotFoundError("Godot not found. Pass --godot with the Godot console executable.")


def stop_process_tree(process):
    """Stop the engine and its helpers (e.g. Blender or Xvfb) on timeout."""
    if os.name == "nt":
        try:
            subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
        except (OSError, subprocess.TimeoutExpired):
            pass
    else:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    if process.poll() is None:
        process.kill()
    process.wait()


def run_check(name, command, marker, timeout, directory, env=None):
    log = directory / (name + ".log")
    start = time.monotonic()
    print(f"[RUN] {name}", flush=True)
    problem = ""
    code = None
    with log.open("wb") as output:
        try:
            process = subprocess.Popen(command, cwd=ROOT, stdout=output,
                                       stderr=subprocess.STDOUT, env=env,
                                       start_new_session=(os.name != "nt"),
                                       creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0)
            try:
                code = process.wait(timeout=timeout)
                if code != 0:
                    problem = f"exit code {code}"
            except subprocess.TimeoutExpired:
                stop_process_tree(process)
                code = process.returncode
                problem = f"timeout after {timeout}s"
            except KeyboardInterrupt:
                stop_process_tree(process)
                raise
        except OSError as exc:
            problem = f"launch failed: {exc}"
    data = log.read_text(encoding="utf-8", errors="replace")
    if not problem and ERROR_PATTERN.search(data):
        problem = "script or shader error in log"
    if not problem and marker and marker not in {line.strip() for line in data.splitlines()}:
        problem = "missing expected PASS marker"
    elapsed = round(time.monotonic() - start, 3)
    print(f"[{'FAIL' if problem else 'PASS'}] {name} ({elapsed:.1f}s)" +
          (f": {problem}" if problem else ""), flush=True)
    if problem:
        print("\n".join(data.splitlines()[-60:]), flush=True)
    return {"name": name, "ok": not problem, "exit_code": code,
            "seconds": elapsed, "reason": problem, "log": log.name}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN"))
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument("--suite", choices=("smoke", "full"), default="smoke")
    scope.add_argument("--probe", action="append", choices=[row[0] for row in PROBES],
                       help="Run one specific probe; repeat to select multiple probes.")
    parser.add_argument("--skip-import", action="store_true",
                        help="Use previously imported project; does not skip script errors in probes.")
    parser.add_argument("--software-graphics", action="store_true",
                        help="Linux only: use Xvfb and Mesa for the graphical landscape probe.")
    parser.add_argument("--keep-going", action="store_true",
                        help="Run remaining probes after a probe fails.")
    parser.add_argument("--log-dir", type=Path)
    parser.add_argument("--import-timeout", type=int, default=1200)
    parser.add_argument("--probe-timeout", type=int, default=180)
    parser.add_argument("--list", action="store_true", help="List selected probes without running Godot.")
    args = parser.parse_args()
    if args.probe:
        selected = set(args.probe)
        probes = [row for row in PROBES if row[0] in selected]
        suite_name = "custom"
    else:
        probes = PROBES[:SMOKE_COUNT] if args.suite == "smoke" else PROBES
        suite_name = args.suite
    if args.import_timeout <= 0 or args.probe_timeout <= 0:
        parser.error("timeouts must be positive")
    for name, _, _ in probes:
        if not (ROOT / "scenes" / "tests" / (name + ".tscn")).is_file():
            parser.error("missing probe scene: " + name)
    if args.list:
        for name, marker, graphical in probes:
            print(f"{name}: {marker} ({'graphical' if graphical else 'headless'})")
        return 0
    try:
        godot = engine_path(args.godot)
    except FileNotFoundError as exc:
        parser.error(str(exc))
    if args.software_graphics and (not sys.platform.startswith("linux") or not shutil.which("xvfb-run")):
        parser.error("--software-graphics requires Linux and xvfb-run")
    if args.skip_import and not (ROOT / ".godot" / "imported").is_dir():
        parser.error("--skip-import requires a previously imported project")
    if args.log_dir:
        directory = args.log_dir.resolve()
        directory.mkdir(parents=True, exist_ok=True)
    else:
        parent = ROOT / "build" / "validation"
        parent.mkdir(parents=True, exist_ok=True)
        directory = Path(tempfile.mkdtemp(prefix="run-", dir=parent))
    print(f"Logs: {directory}", flush=True)
    rows = []
    summary = {"suite": suite_name, "expected_probes": len(probes),
               "selected_probes": [row[0] for row in probes],
               "skip_import": args.skip_import, "software_graphics": args.software_graphics,
               "status": "INCOMPLETE", "completed_probes": 0, "checks": rows}
    def save():
        temporary = directory / "summary.json.tmp"
        temporary.write_text(json.dumps(summary, indent=2), encoding="utf-8")
        temporary.replace(directory / "summary.json")
    save()
    base = [godot, "--path", str(ROOT)]
    rows.append(run_check("engine-version", [godot, "--version"], "", 30, directory))
    if rows[-1]["ok"] and not args.skip_import:
        rows.append(run_check("import", base + ["--headless", "--import"], "", args.import_timeout, directory))
    setup_ok = all(row["ok"] for row in rows)
    save()
    completed = 0
    if setup_ok:
        for name, marker, graphical in probes:
            env = os.environ.copy()
            scene = "res://scenes/tests/" + name + ".tscn"
            command = base + (["--rendering-method", "gl_compatibility"] if graphical else ["--headless"])
            if graphical and args.software_graphics:
                env["LIBGL_ALWAYS_SOFTWARE"] = "1"
                command = ["xvfb-run", "-a"] + command
            rows.append(run_check(name, command + ["--scene", scene], marker, args.probe_timeout, directory, env))
            completed += 1
            summary["completed_probes"] = completed
            save()
            if not rows[-1]["ok"] and not args.keep_going:
                break
    success = setup_ok and completed == len(probes) and all(row["ok"] for row in rows)
    summary["status"] = "PASS" if success else "FAIL"
    summary["completed_probes"] = completed
    save()
    print(f"[Crown validation] {summary['status']} | {completed}/{len(probes)} probes executed | {directory}", flush=True)
    return 0 if success else 1


if __name__ == "__main__":
    sys.exit(main())
