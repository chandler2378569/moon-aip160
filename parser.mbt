///|
priv struct Parser {
  tokens : Array[Token]
  mut index : Int32
  fields : Map[String, Json]
}

///|
priv enum Expr {
  Compare(Array[String], String, Json)
  Pattern(Array[String], String, String, Bool)
  Both(Expr, Expr)
  Either(Expr, Expr)
  Neg(Expr)
}

///|
/// A validated query reusable across records.
struct Filter {
  root : Expr
}

///|
fn Parser::peek(self : Parser) -> Token {
  self.tokens[self.index]
}

///|
fn Parser::take(self : Parser, text : String) -> Bool {
  if self.peek().text == text {
    self.index += 1
    true
  } else {
    false
  }
}

///|
fn Parser::name(self : Parser) -> String raise Diagnostic {
  let t = self.peek()
  guard t.text != "" &&
    letter(t.text[0]) &&
    t.text != "NOT" &&
    t.text != "AND" &&
    t.text != "OR" else {
    raise Invalid("syntax", t.pos, "expected field name")
  }
  self.index += 1
  t.text
}

///|
fn Parser::comparison(self : Parser) -> Expr raise Diagnostic {
  let start = self.peek().pos
  let path = [self.name()]
  while self.take(".") {
    path.push(self.name())
  }
  let key = path.join(".")
  let kind = match self.fields.get(key) {
    Some(String(kind)) => kind
    _ => raise Invalid("unknown_field", start, key)
  }
  let op = self.peek()
  match op.text {
    "=" | "!=" | "<" | "<=" | ">" | ">=" | ":" => self.index += 1
    _ => raise Invalid("syntax", op.pos, "expected comparison operator")
  }
  guard (kind == "string[]") == (op.text == ":") else {
    raise Invalid("type_error", op.pos, "use : only for string[]")
  }
  let at = self.peek().pos
  let minus = self.take("-")
  let t = self.peek()
  if minus && t.pos != at + 1 {
    raise Invalid("syntax", at, "expected digits immediately after sign")
  }
  guard t.text != "" && (digit(t.text[0]) || t.text[0] == '"') else {
    raise Invalid("syntax", at, "expected a quoted string or integer")
  }
  self.index += 1
  let raw = if minus { "-" + t.text } else { t.text }
  let value = @json.parse(raw) catch {
    _ => raise Invalid("syntax", at, "invalid JSON literal")
  }
  match (kind, value) {
    ("int", Number(n, ..)) => {
      guard n >= -2147483648.0 && n <= 2147483647.0 else {
        raise Invalid("type_error", at, "integer outside signed 32-bit range")
      }
    }
    ("string" | "string[]", String(s)) =>
      if (op.text == "=" || op.text == "!=") && s.contains("*") {
        let last = s.length() - 1
        let leading = s[0] == '*'
        let literal = if leading { s[1:] } else { s[:last] }
        if (!leading && s[last] != '*') || literal.contains("*") {
          raise Invalid("unsupported", at, "use a single * at the start or end")
        }
        return Pattern(path, op.text, literal.to_owned(), leading)
      }
    _ => raise Invalid("type_error", at, "literal incompatible with " + kind)
  }
  Compare(path, op.text, value)
}

///|
fn Parser::term(self : Parser, depth : Int32) -> Expr raise Diagnostic {
  let negated = self.take("NOT") || self.take("-")
  if negated && (self.peek().text == "NOT" || self.peek().text == "-") {
    raise Invalid("syntax", self.peek().pos, "parenthesize a nested negation")
  }
  let term = if self.peek().text == "(" {
    if depth >= 48 {
      raise Invalid("limit", self.peek().pos, "nesting too deep")
    }
    self.index += 1
    let child = self.conjunction(depth + 1)
    if !self.take(")") {
      raise Invalid("missing_parenthesis", self.peek().pos, "expected )")
    }
    child
  } else {
    self.comparison()
  }
  if negated {
    Neg(term)
  } else {
    term
  }
}

///|
/// In AIP-160 OR binds tighter than AND.
fn Parser::alternatives(self : Parser, depth : Int32) -> Expr raise Diagnostic {
  let mut result = self.term(depth)
  while self.take("OR") {
    result = Either(result, self.term(depth))
  }
  result
}

///|
fn Parser::conjunction(self : Parser, depth : Int32) -> Expr raise Diagnostic {
  let mut result = self.alternatives(depth)
  while self.take("AND") {
    result = Both(result, self.alternatives(depth))
  }
  result
}

///|
/// Compile a filter against a flat object of dotted paths and field types.
pub fn compile(source : String, schema : Json) -> Filter raise Diagnostic {
  guard schema is Object(fields) else {
    raise Invalid("schema", 0, "expected object")
  }
  for key, field in fields {
    match field {
      String("int" | "string" | "string[]") => ()
      _ => raise Invalid("schema", 0, "unsupported field type for " + key)
    }
    let mut prefix = ""
    for part in key.split(".") {
      let name = part.to_owned()
      guard name != "" &&
        letter(name[0]) &&
        name != "NOT" &&
        name != "AND" &&
        name != "OR" else {
        raise Invalid("schema", 0, "invalid path: " + key)
      }
      for i = 1; i < name.length(); i = i + 1 {
        guard letter(name[i]) || digit(name[i]) else {
          raise Invalid("schema", 0, "invalid path: " + key)
        }
      }
      if prefix != "" && fields.contains(prefix) {
        raise Invalid("schema", 0, "scalar cannot contain fields: " + prefix)
      }
      prefix = if prefix == "" { name } else { prefix + "." + name }
    }
  }
  let p : Parser = { tokens: lex(source), index: 0, fields, }
  let root = p.conjunction(0)
  if p.peek().text != "" {
    raise Invalid("syntax", p.peek().pos, "unexpected trailing input")
  }
  { root, }
}
