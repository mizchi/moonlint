///|
fn test_lint(source : String) -> String raise {
  let warnings = @moonlint.lint_source(source, name="<lint test>")
  let formatted = warnings.map(warning => Show::to_string(warning))
  "[\{formatted.join(", ")}]"
}

///|
let match_try_question =
  #|fn main {
  #|  let foo = match (try? f()) {
  #|    Ok(_) => "ok"
  #|    Err(_) =>
  #|      match (try? f()) {
  #|        Ok(_) => "ok"
  #|        Err(_) => "failed"
  #|      }
  #|  }
  #|  println(foo)
  #|}

///|
test "match try?" {
  let warnings = test_lint(match_try_question)
  inspect(
    warnings,
    content="[MatchTryQuestion(<lint test>-2:13-9:4), MatchTryQuestion(<lint test>-5:7-8:8)]",
  )
}

///|
let string_literal_multiply_number =
  #|fn main {
  #|  let x = "hello" * 3
  #|}

///|
test "string literal multiply number" {
  let warnings = test_lint(string_literal_multiply_number)
  inspect(
    warnings,
    content="[StringLiteralMultiplyNumber(<lint test>-2:11-2:22)]",
  )
}

///|
test "legacy try? after a Unicode string" {
  let source =
    #|fn main {
    #|  let _ = "😀 try?"
    #|  let _ = match (try? f()) { Ok(_) => 0; Err(_) => 1 }
    #|}
  let warnings = @moonlint.lint_source(source)
  guard warnings is [@moonlint.MatchTryQuestion(_)] else {
    fail("expected one warning for the legacy try? expression")
  }
}
