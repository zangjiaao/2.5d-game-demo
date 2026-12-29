"""One command to generate the street and check collisions in the actual Godot scenes."""
import argparse
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def run(*args):
    print("+", *args, flush=True)
    result = subprocess.run(args, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, check=False)
    print(result.stdout)
    # Some engine parse errors leave a successful process exit status.
    if result.returncode or "ERROR:" in result.stdout or "Traceback (most recent call last)" in result.stdout:
        raise SystemExit(result.returncode or 1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=ROOT / "data/town/street.json")
    parser.add_argument("--blender", default=os.getenv("BLENDER", "blender"))
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    parser.add_argument("--assets-only", action="store_true", help="Stop at the four-view review sheets")
    args = parser.parse_args()
    run(sys.executable, "tools/town/test_layout.py")
    run(args.blender, "--background", "--factory-startup", "--python-exit-code", "1",
        "--python", "tools/town/generate.py", "--", args.config.resolve())
    print("Four-view sheets and reports:", ROOT / "generated/town/.source")
    if not args.assets_only:
        godot = [args.godot, "--headless", "--path", "."]
        run(*godot, "--import")
        for test in ("tools/qa_walkability_flow.gd", "tools/town/qa_doors.gd", "tests/run_tests.gd"):
            run(*godot, "--fixed-fps", "60", "--script", "res://" + test)
        run(*godot, "--fixed-fps", "60", "res://tests/test_physics.tscn")


if __name__ == "__main__":
    main()
