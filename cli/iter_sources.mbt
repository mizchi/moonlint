///|
#callsite(autofill(loc))
fn is_directory(path : String, loc~ : SourceLoc) -> Bool raise Error {
  @fs.is_dir(path) catch {
    err =>
      fail(
        "failed to check if \{path} is a directory: \{@debug.to_string(err)}",
        loc~,
      )
  }
}

///|
fn need_ignore(path : String) -> Bool {
  let ignore_list = [
    "target", "_build", ".git", ".mooncakes", ".github", ".moonagent",
  ]
  ignore_list.contains(path)
}

///|
fn get_mbt_path_set_from_base(base : String) -> Array[String] raise Error {
  let mbt_set = Array(capacity=20)
  let path_set = @fs.read_dir(base) catch {
    err => fail("failed to read directory \{base}: \{@debug.to_string(err)}")
  }
  let path_set = {
    let q = @queue.Queue([])
    for path in path_set {
      // ignore target directory
      if !(base == "." && need_ignore(path)) {
        q.push(base + "/" + path)
      }
    } nobreak {
      q
    }
  }
  while !path_set.is_empty() {
    let path = path_set.unsafe_pop()
    if !@fs.path_exists(path) {
      println("invalid path construct by moonlint internal: \{path}")
    }
    if is_directory(path) {
      let new_path_set = @fs.read_dir(path) catch {
        err =>
          fail("failed to read directory \{base}: \{@debug.to_string(err)}")
      }
      for new_path in new_path_set {
        path_set.push(path + "/" + new_path)
      }
    } else if path.has_suffix(".mbt") {
      mbt_set.push(path)
    }
  } nobreak {
    return mbt_set
  }
}

///|
fn load_src_location() -> String raise {
  if @fs.path_exists("moon.mod") {
    let text = @fs.read_file_to_string("moon.mod")
    let result = @moon_config.parse_moon_mod(text, name="moon.mod")
    if result.diagnostics.errors.length() > 0 {
      fail(@debug.to_string(result.diagnostics.errors[0]))
    }
    for statement in result.ast.0 {
      if statement is Assign({ key: "source", value: String(str~, ..), .. }) {
        return str
      }
    }
    return "."
  }
  let text = @fs.read_file_to_string("moon.mod.json")
  let module_info = @json.parse(text)
  if module_info is Object(fields) && fields.get("source") is Some(String(src)) {
    src
  } else {
    "."
  }
}
