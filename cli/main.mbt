///|
fn lint_file(filename : String) -> Array[@moonlint.Warning] raise {
  @moonlint.lint_source(@fs.read_file_to_string(filename), name=filename)
}

///|
fn report_antipattern(
  loc~ : @basic.Location,
  antipattern~ : String,
  suggestion~ : String,
  replace_condition? : String,
) -> String {
  let suggestion = if replace_condition is Some(replace_condition) {
    "If \{replace_condition}, \{suggestion}"
  } else {
    "\{suggestion}"
  }
  let msg =
    $| Found anti-pattern at \{loc}:
    $|
    $| \{antipattern}
    $|
    $| Suggestion: \{suggestion}
    $|
  return msg
}

///|
fn message_for_warning(warning : @moonlint.Warning) -> String {
  match warning {
    MatchTryQuestion(loc) => {
      let antipattern =
        #|     match (try? expr) {
        #|       Ok(value) => <branch_ok>
        #|       Err(err) => <branch_err>
        #|     }
      let suggestion =
        #|rewrite to:
        #|
        #|     try expr catch {
        #|       err => <branch_err>
        #|     } noraise {
        #|       value => <branch_ok>
        #|     }
      return report_antipattern(loc~, antipattern~, suggestion~)
    }
    StringLiteralMultiplyNumber(loc) => {
      let antipattern =
        #|     "<string literal>" * n
      let suggestion =
        #|rewrite to:
        #|
        #|     "<string literal>".repeat(n)
      let replace_condition = "n was an integer expression"
      return report_antipattern(
        loc~,
        antipattern~,
        suggestion~,
        replace_condition~,
      )
    }
  }
}

///|
fn main {
  let filenames = @env.args()[1:].to_owned()
  for filename in filenames {
    if filename == "--help" || filename == "-h" {
      println("usage: moonlint.exe <file1> <file2> ...")
      return
    }
  }
  if filenames.length() == 0 {
    let base = load_src_location() catch {
      err => {
        println("failed to load module info: \{err}")
        panic()
      }
    }
    let mbt_set = get_mbt_path_set_from_base(base) catch {
      err => {
        println("failed when finding source files: \{err}")
        panic()
      }
    }
    for filename in mbt_set {
      filenames.push(filename)
    }
  }
  // make output more human-friendly
  println(" ")
  for filename in filenames {
    let warnings = lint_file(filename) catch {
      err => {
        println(err)
        panic()
      }
    }
    for warning in warnings {
      let msg = message_for_warning(warning)
      println(msg)
    }
  }
}
