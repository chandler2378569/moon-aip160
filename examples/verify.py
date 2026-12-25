"""Run the acceptance fixtures through the MoonBit CLI. No Python packages needed."""
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
data = json.loads((root / "examples/cases.json").read_text(encoding="utf8"))
for group, field, status in [("positive", "ids", 0), ("negative", "error", 2)]:
    for name, expression, expected in data[group]:
        proc = subprocess.run(
            ["moon", "run", "cmd/filter", "--", expression,
             json.dumps(data["schema"]), json.dumps(data["records"])],
            cwd=root, capture_output=True, encoding="utf8")
        if proc.returncode != status or json.loads(proc.stdout)[field] != expected:
            raise SystemExit(f"{name}: {proc.returncode} {proc.stdout} {proc.stderr}")
        print(name, "ok")
