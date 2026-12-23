#!/usr/bin/env python3
"""Unified verification runner for all Cyber-Mech-Runner *_verify.tscn suites."""
import glob
import os
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TESTS_DIR = os.path.join(ROOT, "tests")

def main():
    scenes = sorted(glob.glob(os.path.join(TESTS_DIR, "*_verify.tscn")))
    if not scenes:
        print("No *_verify.tscn scenes found.")
        return 1

    headless = "--windowed" not in sys.argv
    passed = []
    failed = []

    for sc in scenes:
        name = os.path.basename(sc)
        res_path = f"res://tests/{name}"
        cmd = ["godot"]
        if headless:
            cmd += ["--headless", "--audio-driver", "Dummy"]
        cmd += ["--path", ROOT, res_path]

        # Skip parallax_verify.tscn when headless since it renders 12 offscreen screenshots up to 2560x1080
        if headless and name == "parallax_verify.tscn":
            print(f"[SKIP-HEADLESS] {name} (run with --windowed for full 2560x1080 offscreen render test)", flush=True)
            continue

        t0 = time.time()
        timeout_sec = 90 if name == "boss_arena_verify.tscn" else 35
        try:
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout_sec)
            dt = time.time() - t0
            out = proc.stdout + "\n" + proc.stderr
            has_fail = ("FAIL:" in out) or ("SCRIPT ERROR:" in out) or (proc.returncode != 0)
            if has_fail:
                print(f"[FAIL] {name} ({dt:.1f}s) rc={proc.returncode}", flush=True)
                for line in out.splitlines():
                    if any(k in line for k in ("FAIL:", "SCRIPT ERROR:", "ERROR:", "SUMMARY:")):
                        print("   ", line, flush=True)
                failed.append(name)
            else:
                print(f"[PASS] {name} ({dt:.1f}s)", flush=True)
                passed.append(name)
        except subprocess.TimeoutExpired:
            print(f"[TIMEOUT] {name} (> {timeout_sec}s)", flush=True)
            failed.append(name)

    print(f"\n=== UNIFIED VERIFY: {len(passed)} passed, {len(failed)} failed ===")
    return 0 if not failed else 1

if __name__ == "__main__":
    sys.exit(main())
