///|
let schema : Json = {
  "state": "string",
  "score": "int",
  "owner.city": "string",
  "tags": "string[]",
}

///|
fn check_error(input : String, code : String, at : Int32) -> Unit raise {
  try {
    let _ = @moon_aip160.compile(input, schema)
    fail("should reject: " + input)
  } catch {
    @moon_aip160.Invalid(name, pos, _) => {
      assert_eq(name, code)
      assert_eq(pos, at)
    }
    e => raise e
  }
}

///|
test "OR groups first" {
  let q = @moon_aip160.compile("score = 1 AND score = 2 OR score = 3", schema)
  assert_eq(q.explain(), "(score = 1 AND (score = 2 OR score = 3))")
  assert_false(q.matches({ "score": 3 }))
}

///|
test "unknown field in short circuit branch" {
  check_error("score = 1 OR nope = 1", "unknown_field", 13)
}
