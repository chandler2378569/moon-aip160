///|
fn die(code : String, pos : Int32, message : String) -> Unit {
  let report : Json = {
    "error": Json::string(code),
    "offset": Json::number(pos.to_double()),
    "message": Json::string(message),
  }
  println(report.stringify())
  @env.exit(2)
}

///|
fn decode(text : String) -> Json {
  @json.parse(text, reject_duplicate_keys=true) catch {
    _ => {
      die("invalid_json", 0, "expected JSON with unique keys")
      Json::null()
    }
  }
}

///|
#cfg(target="js")
fn arguments() -> Array[String] {
  let raw = @env.args()
  if raw.length() < 2 {
    ["filter"]
  } else {
    raw[1:].to_owned()
  }
}

///|
#cfg(not(target="js"))
fn arguments() -> Array[String] {
  @env.args()
}

///|
fn main {
  let args = arguments()
  let (text, schema, rows) : (String, Json, Json) = match args {
    [_] | [_, "--demo"] =>
      (
        "state = \"open\" AND score >= 80 OR owner.city = \"SZ\"",
        { "state": "string", "score": "int", "owner.city": "string" },
        [
          { "id": 1, "state": "open", "score": 90, "owner": { "city": "BJ" } },
          { "id": 2, "state": "open", "score": 20, "owner": { "city": "SZ" } },
          { "id": 3, "state": "closed", "score": 50, "owner": { "city": "SZ" } },
          { "id": 4, "state": "open", "score": 10 },
        ],
      )
    [_, query, fields, data] => (query, decode(fields), decode(data))
    _ => {
      println("Usage: moon run cmd/filter -- FILTER SCHEMA_JSON RECORDS_JSON")
      @env.exit(2)
    }
  }
  guard rows is Array(records) else {
    die("invalid_records", 0, "expected a JSON array")
    return
  }
  let filter = @aip.compile(text, schema) catch {
    Invalid(code, pos, reason) => {
      die(code, pos, reason)
      return
    }
  }
  let matches : Array[Json] = []
  for row in records {
    guard row is Object(obj) else {
      die("invalid_records", 0, "expected objects")
      return
    }
    guard obj.get("id") is Some(id) else {
      die("invalid_records", 0, "each object must include id")
      return
    }
    if filter.matches(row) {
      matches.push(id)
    }
  }
  let result : Json = {
    "grouping": Json::string(filter.explain()),
    "ids": Json::array(matches),
  }
  println(result.stringify())
}
