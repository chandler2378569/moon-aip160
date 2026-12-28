///|
test "evaluation distinguishes negative from unknown for nested fields" {
  let q = @moon_aip160.compile("owner.city != \"SZ\"", schema)
  assert_true(q.evaluate({ "owner": { "city": "SZ" } }) == Some(false))
  assert_true(q.evaluate({ "owner": { "city": "SH" } }) == Some(true))
  let incomplete : Array[Json] = [
    {},
    { "owner": null },
    { "owner": 7 },
    { "owner": { "city": false } },
  ]
  for row in incomplete {
    assert_true(q.evaluate(row) == None)
    assert_false(q.matches(row))
  }
}

///|
test "all nine pairs for AND and OR agree with three-valued truth tables" {
  let fields : Json = { "a": "int", "b": "int" }
  let both = @moon_aip160.compile("a = 1 AND b = 1", fields)
  let either = @moon_aip160.compile("a = 1 OR b = 1", fields)
  let values : Array[Json] = [1, 0, null]
  let t = Some(true)
  let f = Some(false)
  let u : Bool? = None
  let conjunction = [[t, f, u], [f, f, f], [u, f, u]]
  let disjunction = [[t, t, t], [t, f, u], [t, u, u]]
  for i, a in values {
    for j, b in values {
      let row : Json = { "a": a, "b": b }
      assert_true(both.evaluate(row) == conjunction[i][j])
      assert_true(either.evaluate(row) == disjunction[i][j])
      assert_true(both.matches(row) == (conjunction[i][j] == t))
      assert_true(either.matches(row) == (disjunction[i][j] == t))
    }
  }
}

///|
test "negating membership preserves unknown for malformed arrays" {
  let q = @moon_aip160.compile("NOT tags:\"blue\"", { "tags": "string[]" })
  assert_true(q.evaluate({ "tags": ["blue", 3] }) == None)
  assert_true(q.evaluate({ "tags": [] }) == Some(true))
  assert_true(q.evaluate({ "tags": ["blue"] }) == Some(false))
}

///|
test "negated pattern distinguishes missing from prefix mismatch" {
  let q = @moon_aip160.compile("NOT state = \"open*\"", schema)
  assert_true(q.evaluate({}) == None)
  assert_true(q.evaluate({ "state": "closed" }) == Some(true))
  assert_true(q.evaluate({ "state": "open-1" }) == Some(false))
}
