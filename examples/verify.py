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

# Verify the error contract without depending on key order or message wording.
schema = '{"score":"int"}'
for label, args, want in [
    ("usage", ["missing"], dict(error="usage", source="arguments")),
    ("bad schema", ["score=1", "{", "[]"], dict(error="invalid_json", source="schema")),
    ("duplicate", ["score=1", schema, '[{"id":1,"id":2}]'],
     dict(error="invalid_json", source="records")),
    ("null id", ["score=1", schema, '[{"id":1},{"id":null}]'],
     dict(error="invalid_records", record=2)),
    ("missing id", ["score=1", schema, '[{}]'], dict(error="invalid_records", record=1)),
    ("CRLF", ["score=1 AND\r\n  typo=2", schema, "[]"],
     dict(error="unknown_field", source="filter", line=2, column=3, offset=15)),
    ("end of input", ["score=1 OR\n", schema, "[]"], dict(error="syntax", line=2, column=1)),
]:
    result = subprocess.run(["moon", "run", "cmd/filter", "--", *args],
                            cwd=root, capture_output=True, encoding="utf8")
    if result.returncode != 2 or not want.items() <= json.loads(result.stdout).items():
        raise SystemExit(f"{label}: {result.stdout} {result.stderr}")
    print(label, "ok")
