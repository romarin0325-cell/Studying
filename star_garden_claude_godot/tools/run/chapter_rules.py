#!/usr/bin/env python3
"""Run independent rule checks without hiding the engine's exit/error output.

From the edition directory:
  python tools/run/chapter_rules.py --godot godot --out work/chapter-rules
The existing fullqa.sh is deliberately not edited by this component.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
from datetime import datetime, timezone

EDITION = Path(__file__).resolve().parents[2]
TESTS = [
    ("chapter-rules", "res://tools/chapter_rules_check.gd", r"CHAPTER_RULES checks=\d+ errors=0"),
    ("release", "res://tools/check_release.gd", r"EDITION public tests \d+ errors 0"),
    ("modes", "res://tools/modes_digest.gd", r"^D play_twin "),
    ("forecast", "res://tools/forecast_check.gd", r"FORECAST waves=\d+.*wrong=0"),
]

def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=EDITION, text=True).strip()

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--out", type=Path, default=Path("work/chapter-rules"))
    ns = ap.parse_args()
    out = ns.out if ns.out.is_absolute() else EDITION / ns.out
    out.mkdir(parents=True, exist_ok=True)
    version = subprocess.run([ns.godot, "--version"], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if version.returncode:
        print(version.stdout, file=sys.stderr)
        return version.returncode
    sources = sorted([*EDITION.glob("game/combat/*.gd"), *EDITION.glob("game/core/*.gd"),
                      *EDITION.glob("game/content/*.json"), *EDITION.glob("game/profile/*.gd"),
                      EDITION / "game/tools/chapter_rules_check.gd"])
    manifest = {
        "started_utc": datetime.now(timezone.utc).isoformat(),
        "engine": version.stdout.strip(), "head_at_run": git("rev-parse", "HEAD"),
        "working_tree_changes": git("status", "--short"),
        "source_sha256": {str(p.relative_to(EDITION)): hashlib.sha256(p.read_bytes()).hexdigest() for p in sources},
        "fixed_step_seconds": 0.05, "focused_fixture_seed": 20270101, "results": [],
    }
    failed = False
    for label, script, required in TESTS:
        command = [ns.godot, "--headless", "--path", "game", "--script", script]
        started = time.monotonic()
        try:
            run = subprocess.run(command, cwd=EDITION, text=True, stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, timeout=600)
            content, code = run.stdout, run.returncode
        except subprocess.TimeoutExpired as exc:
            content = exc.stdout or ""
            if isinstance(content, bytes): content = content.decode("utf-8", errors="replace")
            content += "\nRUNNER TIMEOUT (600 seconds)\n"
            code = 124
        logfile = out / f"{label}.log"
        logfile.write_text(content, encoding="utf-8")
        errors = [line for line in content.splitlines() if re.match(r"^(?:SCRIPT ERROR:|ERROR:|FAIL )", line)]
        passed = code == 0 and not errors and re.search(required, content, re.M) is not None
        digest_match = None
        if label == "modes":
            expected = (EDITION / "tools/run/modes_before.txt").read_text().splitlines()
            actual = [line for line in content.splitlines() if line.startswith("D ")]
            digest_match = actual == expected
            passed = passed and digest_match
        item = {"test": label, "command": command, "exit_code": code, "seconds": round(time.monotonic()-started, 3),
                "passed": passed, "engine_errors": errors, "log": logfile.name,
                "log_sha256": hashlib.sha256(logfile.read_bytes()).hexdigest()}
        if digest_match is not None: item["baseline_digest_match"] = digest_match
        manifest["results"].append(item)
        failed = failed or not passed
        print(f"{label}: exit={code} passed={passed} seconds={item['seconds']}", flush=True)
    manifest["passed"] = not failed
    manifest["finished_utc"] = datetime.now(timezone.utc).isoformat()
    (out / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    return int(failed)

if __name__ == "__main__":
    raise SystemExit(main())
