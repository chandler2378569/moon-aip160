///|
test "explicit parentheses change grouping" {
  let f = @moon_aip160.compile("(score = 1 AND score = 2) OR score = 3", schema)
  assert_true(f.matches({ "score": 3 }))
}

///|
test "negative comparison and unary negation are distinct" {
  let a = @moon_aip160.compile("-score = -5", schema)
  let b = @moon_aip160.compile("NOT (score = -5)", schema)
  for r in [({ "score": -5 } : Json), { "score": 5 }, {}] {
    assert_eq(a.matches(r), b.matches(r))
  }
  assert_true(a.matches({ "score": 5 }))
  assert_false(a.matches({ "score": -5 }))
}

///|
test "missing parents are unknown including negated comparisons" {
  for src in ["owner.city != \"NY\"", "NOT owner.city = \"NY\""] {
    let q = @moon_aip160.compile(src, schema)
    assert_false(q.matches({}))
    assert_false(q.matches({ "owner": null }))
    assert_false(q.matches({ "owner": { "city": 7 } }))
    assert_true(q.matches({ "owner": { "city": "BJ" } }))
  }
}

///|
test "definite true can satisfy OR despite a missing sibling" {
  let f = @moon_aip160.compile("owner.city = \"X\" OR score > 0", schema)
  assert_true(f.matches({ "score": 1 }))
  assert_false(f.matches({ "score": 0 }))
}

///|
test "membership needs exact strings and a valid array" {
  let q = @moon_aip160.compile("tags:\"aa\"", schema)
  assert_true(q.matches({ "tags": ["aa", "b"] }))
  assert_false(q.matches({ "tags": ["aaa"] }))
  assert_false(q.matches({ "tags": ["aa", 7] }))
  assert_false(q.matches({ "tags": "aa" }))
  assert_false(q.matches({ "tags": [] }))
  check_error("tags = \"x\"", "type_error", 5)
  check_error("score:1", "type_error", 5)
}

///|
test "JSON escaped quote and unicode" {
  let q = @moon_aip160.compile("state = \"中文\\\"\\u0041\"", schema)
  assert_true(q.matches({ "state": "中文\"A" }))
  check_error("state = \"\\q\"", "syntax", 8)
}

///|
test "all integer comparisons" {
  for op in ["=", "!=", "<", "<=", ">", ">="] {
    let q = @moon_aip160.compile("score " + op + " 2", schema)
    for n in [1, 2, 3] {
      let expect = match op {
        "=" => n == 2
        "!=" => n != 2
        "<" => n < 2
        "<=" => n <= 2
        ">" => n > 2
        _ => n >= 2
      }
      assert_eq(q.matches({ "score": Json::number(n.to_double()) }), expect)
    }
  }
}

///|
test "integer boundaries and malformed numbers" {
  let q = @moon_aip160.compile(
    "score >= -2147483648 AND score <= 2147483647", schema,
  )
  assert_true(q.matches({ "score": -2147483648.0 }))
  assert_true(q.matches({ "score": 2147483647 }))
  assert_false(q.matches({ "score": 1.25 }))
  check_error("score = 2147483648", "type_error", 8)
  check_error("score = -2147483649", "type_error", 8)
  check_error("score = - 2", "syntax", 8)
  check_error("score = 01", "syntax", 8)
}

///|
test "reject missing terms and extra syntax" {
  check_error("", "syntax", 0)
  check_error("score = 1 AND", "syntax", 13)
  check_error("score = 1)", "syntax", 9)
  check_error("owner..city", "syntax", 6)
  check_error("score == 1", "syntax", 7)
  check_error("score = 1 score = 2", "syntax", 10)
  check_error("state = \"a*b\"", "unsupported", 8)
}

///|
test "resource limits" {
  check_error("(".repeat(49) + "score = 1" + ")".repeat(49), "limit", 48)
  check_error(" ".repeat(8193), "limit", 8192)
  check_error("-".repeat(513), "limit", 512)
}

///|
test "reject glued NOT and ungrouped repeated negations" {
  check_error("NOT(score = 1)", "syntax", 0)
  check_error("NOT-score = 1", "syntax", 0)
  check_error("NOT NOT score = 1", "syntax", 4)
  check_error("--score = 1", "syntax", 1)
  check_error("-NOT score = 1", "syntax", 1)
  check_error("NOT -score = 1", "syntax", 4)
  let q = @moon_aip160.compile("NOT\t(-score = -5)", schema)
  assert_true(q.matches({ "score": -5 }))
}

///|
test "48 explicitly grouped negations stay within the round trip limit" {
  let text = "NOT (".repeat(48) + "score = 2" + ")".repeat(48)
  let f = @moon_aip160.compile(text, schema)
  let again = @moon_aip160.compile(f.explain(), schema)
  assert_true(again.matches({ "score": 2 }))
}

///|
test "invalid unused fields are rejected eagerly" {
  for
    bad in [
      ({ "a": "int", "a.b": "string" } : Json),
      { "a": "int", "b": "float" },
      { "a": "int", "b..c": "int" },
    ] {
    try {
      let _ = @moon_aip160.compile("a = 1", bad)
      fail("accepted bad schema")
    } catch {
      @moon_aip160.Invalid(code, _, _) => assert_eq(code, "schema")
      e => raise e
    }
  }
}

///|
test "logical keywords require separators" {
  check_error("score=1OR score=2", "syntax", 7)
  check_error("score=1 AND(score=2)", "syntax", 8)
}

///|
test "explanation round trips" {
  let q = @moon_aip160.compile(
    "NOT (tags:\"red\" OR score=-12) AND state != \"closed\"", schema,
  )
  let f = @moon_aip160.compile(q.explain(), schema)
  assert_eq(f.explain(), q.explain())
}

///|
test "error offsets count UTF-16 code units" {
  let s = "state = \"🐈\" OR "
  check_error(s + "missing = 1", "unknown_field", s.length())
}
