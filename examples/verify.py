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

# Verify the public JSON contract, including the original two-key default.
inventory = json.loads((root / "examples/inventory.json").read_text(encoding="utf8"))
demo = dict(grouping='(state = "open" AND (score >= 80 OR owner.city = "SZ"))', ids=[1, 2])
for label, args, expected, status in [
    ("legacy demo", ["--demo"], demo, 0),
    ("audit demo", ["--audit", "--demo"], dict(demo, rejected_ids=[3], unknown_ids=[4]), 0),
    ("warehouse audit", ["--audit", inventory["filter"], json.dumps(inventory["schema"]),
                         json.dumps(inventory["records"])], inventory["expected"], 0),
    ("audit input error", ["--audit", "score=1", schema, '[{"id":1,"score":1},{}]'],
     dict(error="invalid_records", record=2, source="records"), 2),
]:
    proc = subprocess.run(["moon", "run", "cmd/filter", "--", *args], cwd=root,
                          capture_output=True, encoding="utf8")
    got = json.loads(proc.stdout)
    valid = got == expected if status == 0 else (
        expected.items() <= got.items() and not {"ids", "rejected_ids", "unknown_ids"}.intersection(got))
    if proc.returncode != status or not valid:
        raise SystemExit(f"{label}: {proc.returncode} {proc.stdout} {proc.stderr}")
    print(label, "ok")
