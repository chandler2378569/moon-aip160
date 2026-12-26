///|
test "prefix and suffix are anchored and case sensitive" {
  let prefix = @moon_aip160.compile("state = \"open*\"", schema)
  assert_true(prefix.matches({ "state": "open" }))
  assert_true(prefix.matches({ "state": "open-1" }))
  assert_false(prefix.matches({ "state": "reopen" }))
  assert_false(prefix.matches({ "state": "OPEN" }))
  let suffix = @moon_aip160.compile("owner.city = \"*市\"", schema)
  assert_true(suffix.matches({ "owner": { "city": "深圳市" } }))
  assert_false(suffix.matches({ "owner": { "city": "市区" } }))
  assert_eq(suffix.explain(), "owner.city = \"*市\"")
}

///|
test "wildcard inequality preserves unknown" {
  let q = @moon_aip160.compile("owner.city != \"*Z\"", schema)
  assert_false(q.matches({}))
  assert_false(q.matches({ "owner": { "city": 7 } }))
  assert_true(q.matches({ "owner": { "city": "BJ" } }))
  assert_false(q.matches({ "owner": { "city": "SZ" } }))
}

///|
test "bare star matches even an empty string, not a missing field" {
  let q = @moon_aip160.compile("state = \"*\"", schema)
  assert_true(q.matches({ "state": "" }))
  assert_false(q.matches({}))
  assert_false(q.matches({ "state": null }))
  check_error("state = \"**\"", "unsupported", 8)
  check_error("state = \"*a*\"", "unsupported", 8)
}

///|
test "star is literal for array membership and ordering" {
  let q = @moon_aip160.compile("tags:\"*\" AND state >= \"*\"", schema)
  assert_true(q.matches({ "tags": ["*"], "state": "*" }))
  assert_false(q.matches({ "tags": ["blue"], "state": "a" }))
}
