///|
pub enum Warning {
  MatchTryQuestion(Location)
  StringLiteralMultiplyNumber(Location)
}

///|
priv struct LintEnv {
  warnings : Array[Warning]
  legacy_try_offsets : @hashset.HashSet[Int32]
}

///|
impl @syntax.IterVisitor for LintEnv with fn visit_Expr(env, expr) {
  if expr
    is Match(
      expr=Group(
        expr=TryOperator(kind=Exclamation, try_loc~, ..),
        group=Paren,
        loc=_,
      ),
      cases=_,
      match_loc=_,
      loc~,
    ) &&
    env.legacy_try_offsets.contains(try_loc.start.cnum) {
    /// curresponding anti-pattern:
    /// 
    /// ```pesudo mbt code
    /// match (try? expr) {
    ///   Ok(value) => <branch_ok>
    ///   Err(err) => <branch_err>
    /// }
    /// ```
    /// 
    /// should be replaced with:
    /// 
    /// ```pesudo mbt code
    /// try expr catch {
    ///   err => <branch_err>
    /// } noraise {
    ///   value => <branch_ok>
    /// }
    /// ```
    env.warnings.push(Warning::MatchTryQuestion(loc))
  }
  if expr
    is Infix(
      op={ name: Ident(name="*"), .. },
      lhs=Constant(c=String(_), ..),
      rhs=_,
      loc~,
    ) {
    /// curresponding anti-pattern:
    /// 
    /// ```pesudo mbt code
    /// "<string literal>" * n
    /// ```
    /// 
    /// if n was an integer expression, it should be replaced with:
    /// 
    /// ```pesudo mbt code
    /// "<string literal>".repeat(n)
    /// ```
    env.warnings.push(Warning::StringLiteralMultiplyNumber(loc))
  }
  @syntax.IterVisitor::visit_Expr(@syntax.IterVisitor::base(env), expr)
}

///|
pub impl Show for Warning with fn output(self, logger) {
  match self {
    MatchTryQuestion(loc) => logger.write_string("MatchTryQuestion(\{loc})")
    StringLiteralMultiplyNumber(loc) =>
      logger.write_string("StringLiteralMultiplyNumber(\{loc})")
  }
}

///|
fn lint_impls(
  impls : Impls,
  legacy_try_offsets : @hashset.HashSet[Int32],
) -> Array[Warning] {
  let env = { warnings: [], legacy_try_offsets, }
  for impl_ in impls {
    @syntax.IterVisitor::visit_Impl(env, impl_)
  }
  env.warnings
}

///|
pub fn lint(impls : Impls) -> Array[Warning] {
  lint_impls(impls, @hashset.HashSet([]))
}

///|
pub fn lint_source(
  source : String,
  name~ : String = "",
) -> Array[Warning] raise {
  let tokens = @lexer.tokens_from_string(source, name~, comment=false).tokens
  let old_operators = []
  let legacy_try_offsets = @hashset.HashSet([])
  for (token, start, end) in tokens {
    if token is @tokens.TRY_QUESTION {
      legacy_try_offsets.insert(start.cnum)
      old_operators.push(end.cnum - 1)
    }
  }
  // The parser accepts try!. Reuse its syntax tree and keep the original offsets.
  let normalized = if old_operators.is_empty() {
    source
  } else {
    let chars = source.to_array()
    for offset in old_operators {
      chars[offset] = '!'
    }
    String::from_array(chars)
  }
  let (impls, reports) = @parser.parse_string(normalized, name~)
  if reports.length() > 0 {
    fail(Show::to_string(reports[0]))
  }
  lint_impls(impls, legacy_try_offsets)
}
