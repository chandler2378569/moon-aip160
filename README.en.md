# moon-aip160

[中文](README.md) · [Fixtures](examples/cases.json) · [MIT license](LICENSE)

Compile an explicit Boolean subset of [Google AIP-160](https://google.aip.dev/160) in MoonBit and test it against local JSON records. This repository targets 0.2.0. For the new evaluate method and audit flag, run from source. The published 0.1.0 package provides compile, explain and matches.

## Quick start

Install the [MoonBit toolchain](https://www.moonbitlang.com/download). From the repository root, run

~~~sh
moon check --deny-warn
moon build
moon test
moon run cmd/filter -- --audit --demo
python3 examples/verify.py
~~~

The demo returns open tickets where either the score is at least 80 or the owner is in Shenzhen. OR binds more tightly than AND. The selected IDs are 1 and 2. Ticket 3 is closed. Ticket 4 has a low score and no owner, so the filter cannot decide whether it qualifies.

## API and CLI

Import the root package as @aip as shown in [cmd/filter/moon.pkg](cmd/filter/moon.pkg). In a context that handles Diagnostic, compile once and reuse the filter.

~~~moonbit
let q = @aip.compile("stock.available < 5", { "stock.available": "int" })
println(q.explain())
println(q.matches({ "stock": { "available": 2 } }))
~~~

The evaluate method returns Some(true), Some(false) or None. Missing, null and incorrectly typed operands produce unknown. Negation preserves unknown. A false operand settles AND and a true operand settles OR. The matches method selects only definite true results.

Pass FILTER SCHEMA_JSON RECORDS_JSON as three arguments after the moon run separator. Use only small, non-sensitive examples. Each record must be an object with a nonempty string or numeric id. Output includes grouping and ids. Prefix the three arguments with --audit to add rejected_ids and unknown_ids. Each array preserves input order including duplicates. See the [inventory example](examples/inventory.json). Invalid input returns JSON with a source and error code and exits with status 2. Expression offsets count UTF-16 units from zero. Lines, columns and record indices start at one.

## Scope

Schema keys are dotted ASCII identifiers. Supported types are signed 32-bit int, string and string[]. Use explicit AND, OR, NOT, unary minus, parentheses, scalar comparisons and colon for exact array membership. String equality and inequality allow a single leading or trailing wildcard. Strings use JSON double quotes. Limits are 8192 UTF-16 units, 512 tokens and 48 levels of parentheses. Implicit conjunction, fuzzy search, functions, timestamps, full map semantics and SQL generation are outside this subset.

The runtime uses MoonBit core. Python 3 runs acceptance fixtures only. Test data is fictional. OpenAI Codex assisted with design, implementation, testing and documentation.
