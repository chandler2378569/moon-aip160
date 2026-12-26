///|
#derive(Debug)
pub(all) suberror Diagnostic {
  Invalid(String, Int32, String)
}

///|
priv struct Token {
  text : String
  pos : Int32
}

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t' || c == '\r' || c == '\n'
}

///|
fn letter(c : UInt16) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_'
}

///|
fn digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn lex(input : String) -> Array[Token] raise Diagnostic {
  let n = input.length()
  guard n <= 8192 else { raise Invalid("limit", 8192, "filter too long") }
  let out = []
  let mut i = 0
  while i < n {
    let start = i
    let c = input[i]
    i += 1
    if is_space(c) {
      continue
    }
    if letter(c) {
      while i < n && (letter(input[i]) || digit(input[i])) {
        i += 1
      }
    } else if digit(c) {
      while i < n && digit(input[i]) {
        i += 1
      }
    } else if c == '"' {
      let mut closed = false
      while i < n {
        let ch = input[i]
        i += 1
        if ch == '"' {
          closed = true
          break
        }
        if ch == '\\' && i < n {
          i += 1
        }
      }
      guard closed else {
        raise Invalid("unterminated_string", start, "expected closing quote")
      }
    } else if c == '!' || c == '<' || c == '>' {
      if i < n && input[i] == '=' {
        i += 1
      } else if c == '!' {
        raise Invalid("syntax", start, "use != or NOT")
      }
    } else if !(c == '.' ||
      c == '(' ||
      c == ')' ||
      c == '-' ||
      c == '=' ||
      c == ':') {
      raise Invalid("syntax", start, "unexpected character")
    }
    guard out.length() < 512 else {
      raise Invalid("limit", start, "too many tokens")
    }
    let text = input[start:i].to_owned()
    if text == "NOT" && i < n && !is_space(input[i]) {
      raise Invalid(
        "syntax", start, "separate NOT from its operand with whitespace",
      )
    }
    if (text == "AND" || text == "OR") &&
      (
        (start > 0 && !is_space(input[start - 1])) ||
        (i < n && !is_space(input[i]))
      ) {
      raise Invalid(
        "syntax", start, "separate logical operators with whitespace",
      )
    }
    out.push({ text, pos: start, })
  }
  out.push({ text: "", pos: n, })
  out
}
