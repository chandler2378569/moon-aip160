///|
fn die(
  code : String,
  pos : Int32,
  message : String,
  source~ : String,
  query? : String,
  record? : Int32,
) -> Unit {
  let report : Json = {
    "error": Json::string(code),
    "offset": Json::number(pos.to_double()),
    "message": Json::string(message),
    "source": Json::string(source),
  }
  if report is Object(fields) {
    if record is Some(index) {
      fields["record"] = Json::number(index.to_double())
    }
    if query is Some(text) {
      let mut line = 1
      let mut column = 1
      for i = 0; i < pos && i < text.length(); i = i + 1 {
        if text[i] == '\r' {
          line += 1
          column = 1
        } else if text[i] == '\n' {
          if i == 0 || text[i - 1] != '\r' {
            line += 1
          }
          column = 1
        } else {
          column += 1
        }
      }
      fields["line"] = Json::number(line.to_double())
      fields["column"] = Json::number(column.to_double())
    }
  }
  println(report.stringify())
  @env.exit(2)
}

///|
fn decode(text : String, source : String) -> Json {
  @json.parse(text, reject_duplicate_keys=true) catch {
    _ => {
      die("invalid_json", 0, "expected JSON with unique keys", source~)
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
  let raw = arguments()
  let audit = raw.length() >= 2 && raw[1] == "--audit"
  let args = if audit { raw[1:].to_owned() } else { raw }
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
    [_, query, fields, data] =>
      (query, decode(fields, "schema"), decode(data, "records"))
    _ => {
      die(
        "usage",
        0,
        "expected [--audit] FILTER SCHEMA_JSON RECORDS_JSON or [--audit] --demo",
        source="arguments",
      )
      return
    }
  }
  guard rows is Array(records) else {
    die("invalid_records", 0, "expected a JSON array", source="records")
    return
  }
  let filter = @aip.compile(text, schema) catch {
    Invalid(code, pos, reason) => {
      if code == "schema" {
        die(code, pos, reason, source="schema")
      } else {
        die(code, pos, reason, source="filter", query=text)
      }
      return
    }
  }
  let matches : Array[Json] = []
  let rejected : Array[Json] = []
  let unknown : Array[Json] = []
  for i, row in records {
    guard row is Object(obj) else {
      die(
        "invalid_records",
        0,
        "expected objects",
        source="records",
        record=i + 1,
      )
      return
    }
    guard obj.get("id") is Some(id) else {
      die(
        "invalid_records",
        0,
        "each object must include id",
        source="records",
        record=i + 1,
      )
      return
    }
    match id {
      String(s) if s != "" => ()
      Number(_, ..) => ()
      _ => {
        die(
          "invalid_records",
          0,
          "id must be a nonempty string or number",
          source="records",
          record=i + 1,
        )
        return
      }
    }
    match filter.evaluate(row) {
      Some(true) => matches.push(id)
      Some(false) => if audit { rejected.push(id) }
      None => if audit { unknown.push(id) }
    }
  }
  let result : Json = {
    "grouping": Json::string(filter.explain()),
    "ids": Json::array(matches),
  }
  if audit && result is Object(fields) {
    fields["rejected_ids"] = Json::array(rejected)
    fields["unknown_ids"] = Json::array(unknown)
  }
  println(result.stringify())
}
