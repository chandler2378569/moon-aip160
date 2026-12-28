///|
fn Expr::explain(self : Expr) -> String {
  match self {
    Compare(path, op, v) => path.join(".") + " " + op + " " + v.stringify()
    Pattern(path, op, literal, leading) => {
      let pattern = if leading { "*" + literal } else { literal + "*" }
      path.join(".") + " " + op + " " + Json::string(pattern).stringify()
    }
    Both(a, b) => "(" + a.explain() + " AND " + b.explain() + ")"
    Either(a, b) => "(" + a.explain() + " OR " + b.explain() + ")"
    Neg(a) => "NOT (" + a.explain() + ")"
  }
}

///|
/// Canonical grouping, useful for diagnosing precedence surprises.
pub fn Filter::explain(self : Filter) -> String {
  self.root.explain()
}

///|
fn ordered(c : Int32, op : String) -> Bool {
  match op {
    "=" => c == 0
    "!=" => c != 0
    "<" => c < 0
    "<=" => c <= 0
    ">" => c > 0
    _ => c >= 0
  }
}

///|
fn lookup(row : Json, path : Array[String]) -> Json? {
  let mut at = row
  for part in path {
    guard at is Object(obj) else { return None }
    guard obj.get(part) is Some(next) else { return None }
    at = next
  }
  Some(at)
}

///|
/// Unknown values propagate through negation, never producing a positive match.
fn Expr::eval(self : Expr, row : Json) -> Bool? {
  match self {
    Both(a, b) =>
      match a.eval(row) {
        Some(false) => Some(false)
        Some(true) => b.eval(row)
        None => if b.eval(row) == Some(false) { Some(false) } else { None }
      }
    Either(a, b) =>
      match a.eval(row) {
        Some(true) => Some(true)
        Some(false) => b.eval(row)
        None => if b.eval(row) == Some(true) { Some(true) } else { None }
      }
    Neg(a) =>
      match a.eval(row) {
        Some(v) => Some(!v)
        None => None
      }
    Pattern(path, op, literal, leading) => {
      guard lookup(row, path) is Some(String(s)) else { return None }
      let hit = if leading {
        s.has_suffix(literal)
      } else {
        s.has_prefix(literal)
      }
      Some(if op == "=" { hit } else { !hit })
    }
    Compare(path, op, value) => {
      guard lookup(row, path) is Some(at) else { return None }
      match (at, value) {
        (Number(x, ..), Number(y, ..)) if x == x.trunc() &&
          x >= -2147483648.0 &&
          x <= 2147483647.0 => Some(ordered(x.compare(y), op))
        (String(x), String(y)) if op != ":" => Some(ordered(x.compare(y), op))
        (Array(xs), String(y)) if op == ":" => {
          let mut found = false
          for item in xs {
            guard item is String(x) else { return None }
            if x == y {
              found = true
            }
          }
          Some(found)
        }
        _ => None
      }
    }
  }
}

///|
/// Evaluate the whole expression. None means the result is indeterminate
/// because a required value is absent, null or incorrectly typed.
/// A decisive branch can still resolve an AND or OR.
pub fn Filter::evaluate(self : Filter, row : Json) -> Bool? {
  self.root.eval(row)
}

///|
/// Only a definite true result selects a record.
pub fn Filter::matches(self : Filter, row : Json) -> Bool {
  self.evaluate(row) == Some(true)
}
