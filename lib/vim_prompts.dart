import 'equation_utils.dart';

/// Equation shape for VIM routing — every Volterra form maps to one recipe.
enum VimEquationShape {
  firstKindLinear,
  firstKindCompound,
  secondKindLinear,
  secondKindCompound,
  secondKindSquaredLhs,
  secondKindCompoundLhs,
}

/// OpenAI prompts for phased VIM solving — equation-locked, shape-specific recipes.
class VimPrompts {
  VimPrompts._();

  static const _labelSequence =
      'Set up → Substitute → Integrate → Simplify → Verify → Result';

  static VimEquationShape shapeOf(EquationInput input) {
    if (input.isFirstKind) {
      return input.hasCompoundIntegrand
          ? VimEquationShape.firstKindCompound
          : VimEquationShape.firstKindLinear;
    }
    if (input.lhsIsSquaredOnFunction) {
      return VimEquationShape.secondKindSquaredLhs;
    }
    if (!input.lhsIsPlain) {
      return VimEquationShape.secondKindCompoundLhs;
    }
    if (input.hasCompoundIntegrand) {
      return VimEquationShape.secondKindCompound;
    }
    return VimEquationShape.secondKindLinear;
  }

  static String shapeLabel(EquationInput input) {
    switch (shapeOf(input)) {
      case VimEquationShape.firstKindLinear:
        return '1st kind · linear ∫ K·y';
      case VimEquationShape.firstKindCompound:
        return '1st kind · compound ∫ G (derivatives / sums in bracket)';
      case VimEquationShape.secondKindLinear:
        return '2nd kind · linear y = f ± ∫ K·y';
      case VimEquationShape.secondKindCompound:
        return '2nd kind · compound ∫ G';
      case VimEquationShape.secondKindSquaredLhs:
        return '2nd kind · squared LHS (y)² = f + ∫…';
      case VimEquationShape.secondKindCompoundLhs:
        return '2nd kind · non-plain LHS';
    }
  }

  /// Token-budget heuristic — equation shapes that expand a lot per VIM step
  /// (compound integrand, fixed limits, squared/non-plain LHS) need more
  /// headroom in the single full-solve response than a plain linear one.
  static bool isHeavy(EquationInput input) =>
      input.hasCompoundIntegrand ||
      input.hasFixedUpperLimit ||
      input.lhsIsSquaredOnFunction ||
      !input.lhsIsPlain;

  static String equationLockLine(EquationInput input) {
    final eq = input.buildBackend().trim();
    final kind = input.isFirstKind ? '1st kind' : '2nd kind';
    return 'PREVIEW EQUATION ($kind — solve exactly by VIM; do not change K, f, limits, or sign):\n$eq';
  }

  /// Prefix for every API call — equation lock + recipe + rules.
  static String solveContext(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final lo = input.effectiveLower;
    final hi = input.effectiveUpper;
    final f = input.effectiveFx;
    final g = input.integralIntegrandExpression;
    final n = input.effectiveIterations;
    final y = input.activeYTerm;
    final solLhs = input.iterateLhs;
    final eqLhs = input.unknownLhs;
    final kindLabel = input.isFirstKind ? 'FIRST KIND' : 'SECOND KIND';
    final sign = input.effectiveIntegralSign == '-' ? '−' : '+';
    final limitsNote = input.hasFixedUpperLimit
        ? 'Fixed limits ∫_$lo^$hi: $hi is constant (not $outer) — still VIM Picard'
        : 'Volterra limits ∫_$lo^$hi: upper limit may depend on $outer';

    final buf = StringBuffer()
      ..writeln(equationLockLine(input))
      ..writeln()
      ..writeln('METHOD: Variational Iteration Method (VIM) ONLY — no other methods.')
      ..writeln('Class: $kindLabel · ${shapeLabel(input)}')
      ..writeln('Unknown to find: $solLhs')
      ..writeln('Iterate symbol: $h   (use $h only — never J, λ, or extra symbols)')
      ..writeln('VIM chain: ${h}_0($outer) → ${h}_1($outer) → … → ${h}_$n($outer) → ans ${h}($outer)')
      ..writeln('Non-integral part: f($outer) = $f')
      ..writeln('Full integrand G inside ∫: $g')
      ..writeln('Limits: $limitsNote')
      ..writeln('Integral sign in equation: $sign')
      ..writeln('Iterations to compute: $n (output sections y1…y$n after y0)')
      ..writeln()
      ..writeln(_vimRecipe(input))
      ..writeln()
      ..writeln(_workedExample(input))
      ..writeln()
      ..writeln(_integrationAlgorithm(input))
      ..writeln()
      ..writeln(_outputRules(input, h: h, outer: outer, inner: inner, y: y, eqLhs: eqLhs));

    if (input.hasFixedUpperLimit) {
      buf.writeln(
        'FIXED LIMITS: ${h}_{j+1}($outer) = $f $sign ∫_$lo^$hi G·${h}_j d$inner; '
        'after ∫ set $inner=$hi (constant) and simplify to $outer only.',
      );
    }

    if (input.effectiveIntegralSign == '-') {
      buf.writeln('SIGN: equation uses MINUS before ∫ — never flip to plus.');
    }

    buf
      ..writeln()
      ..writeln('EVERY ##SECTION must use ##LABEL: $_labelSequence')
      ..writeln('Result line of each section: simplified ${h}_k($outer) = … with NO ∫ left.');

    return buf.toString().trim();
  }

  static String _outputRules(
    EquationInput input, {
    required String h,
    required String outer,
    required String inner,
    required String y,
    required String eqLhs,
  }) {
    final buf = StringBuffer()
      ..writeln('OUTPUT FORMAT (student-readable Unicode — NOT LaTeX):')
      ..writeln('• ∫₀ˣ or ∫_$inner^$outer, x², x³, dy/dt, √x, fractions: (2/15)x⁶ or 3/2')
      ..writeln('• NEVER write \\\\frac, \\\\int, x^{2}, or any backslash command')
      ..writeln('• Exact rational coefficients — NEVER decimals (no 4.666, no 0.333)')
      ..writeln('• Inside ∫: $y → ${h}_j($inner) only — NEVER ${h}_j($outer) inside the integrand')
      ..writeln('• Evaluate every ∫ completely before moving to the next iterate')
      ..writeln('• Do NOT invent symbols not in the equation')
      ..writeln(
        '• Order every polynomial sum by ASCENDING power (lowest degree term '
        'first, e.g. 2x + x³ + (1/4)x⁴ — never the reverse) in every line, '
        'including Result and Final Answer lines',
      );

    if (!input.isFirstKind && !input.lhsIsPlain) {
      buf.writeln('• Equation LHS is $eqLhs; final answer line is still ${h}($outer) = …');
    }
    return buf.toString().trim();
  }

  static String _integrationAlgorithm(EquationInput input) {
    final inner = input.integrationArgument;
    final outer = input.outerVariable;
    final lo = input.effectiveLower;
    final hi = input.effectiveUpper;
    return '''
INTEGRATION ALGORITHM (follow in every yk section):
1. SET UP — write the VIM formula for this step with ∫_$lo^$hi … d$inner
2. SUBSTITUTE — insert the previous iterate (argument $inner, not $outer)
3. EXPAND — multiply kernel × bracket; expand ($outer−$inner)^n if present
4. INTEGRATE — term-by-term antiderivative w.r.t. $inner
5. EVALUATE — apply limits $inner=$lo and $inner=$hi; combine like terms
6. SIMPLIFY — collect powers of $outer; verify NO ∫ remains in the Result line
7. VERIFY — before writing Result, numerically check this iterate against the
   previous one at a concrete point (see VERIFY instruction per section below)''';
  }

  /// Forces a numeric self-check inside the SAME response — no second API
  /// call. Reasoning models are much better at catching their own arithmetic
  /// mistakes when asked to numerically spot-check a result than when just
  /// asked to "double check" in the abstract.
  static String _verifyInstruction(EquationInput input, {required int k}) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    return 'VERIFY (before writing the Result line — this is a self-check, not an extra request): '
        'pick a concrete number for $outer, e.g. $outer=1. Using ${h}_${k - 1}($inner) at a few sample '
        '$inner values inside the integration range, numerically estimate the ∫ term (plug in numbers, '
        'do not just trust the symbolic expansion). Separately evaluate the closed-form ${h}_$k($outer) '
        'you are about to write at $outer=1. If the two numbers do not match, you made an arithmetic or '
        'antiderivative error upstream — redo steps 3–4 (EXPAND/INTEGRATE) before finalizing. Keep the '
        'decimal arithmetic for this check in your own reasoning, NOT in the visible ##LABEL:Verify line — '
        'that line should be ONE short sentence, e.g. "Checked at $outer=1: both sides agree (≈0.0167)." '
        'Only write the Result line once both numbers agree.';
  }

  static String _workedExample(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    switch (shapeOf(input)) {
      case VimEquationShape.firstKindLinear:
        final f = input.effectiveFx;
        final lo = input.effectiveLower;
        final hi = input.effectiveUpper;
        final kernel = input.kernel.trim().isEmpty
            ? input.integralIntegrandExpression
            : input.kernel.trim();
        return 'WORKED PATTERN (∫_$lo^$hi $kernel d$inner = $f):\n'
            '  ${h}_0($outer)=0\n'
            '  R_0($outer)=∫_$lo^$hi $kernel with ${h}_0($inner)−($f) → R_0=−$f → ${h}_1($outer)=$f\n'
            '  R_1: substitute ${h}_1($inner) [replace $outer→$inner in ${h}_1($outer)]; '
            '${h}_2=${h}_1−R_1 (e.g. if ${h}_1=$outer then ${h}_2=2$outer−$outer³/6)';
      case VimEquationShape.firstKindCompound:
        return 'WORKED PATTERN: ∫₀ˣ K·[y+t y′]dt = f → ${h}_0=0; '
            'substitute ${h}_j(t) and d${h}_j/dt ONLY inside […]; residual ${h}_{j+1}=${h}_j−R_j';
      case VimEquationShape.secondKindLinear:
        if (input.hasFixedUpperLimit) {
          return 'WORKED PATTERN: u(x)=3/2 x−1/3−∫₀¹(x−t)u(t)dt → '
              '${h}_0=3/2 x−1/3; ${h}_1=3/2 x−1/3−∫₀¹(x−t)${h}_0(t)dt; evaluate t=0,1';
        }
        return 'WORKED PATTERN: y(x)=x+∫₀ˣ y(t)dt → ${h}_0=x; '
            '${h}_1=x+∫₀ˣ ${h}_0(t)dt = x+x²/2';
      case VimEquationShape.secondKindCompound:
        return 'WORKED PATTERN: y=x³+2x+∫₀ˣ (x−t)²[y+t y′+t²]dt → ${h}_0=x³+2x; '
            'substitute ${h}_j(t) and d${h}_j/dt inside […] only; keep (x−t)² kernel';
      case VimEquationShape.secondKindSquaredLhs:
        return 'WORKED PATTERN: (y)²=x+∫… → ${h}_0=√x; '
            '(${h}_1)²=x+∫…; ${h}_1=√(x+∫…); for k≥2 use binomial approx of ${h}_{k−1} inside ∫';
      case VimEquationShape.secondKindCompoundLhs:
        return 'WORKED PATTERN: non-plain LHS — ${h}_j only inside ∫; '
            'after ∫ solve for ${h}_{j+1}($outer) so the full equation LHS is satisfied';
    }
  }

  static String _vimRecipe(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final lo = input.effectiveLower;
    final hi = input.effectiveUpper;
    final f = input.effectiveFx;
    final g = input.integralIntegrandExpression;
    final sign = input.effectiveIntegralSign == '-' ? '−' : '+';
    final gSub = input.integrandWithIterate(h, 'j');

    switch (shapeOf(input)) {
      case VimEquationShape.firstKindLinear:
        return '''
VIM RECIPE — FIRST KIND (residual form):
  ${h}_0($outer) = 0
  R_j($outer) = ∫_$lo^$hi $gSub d$inner − ($f)
  ${h}_{j+1}($outer) = ${h}_j($outer) − R_j($outer)
FORBIDDEN: ${h}_0=$f; FORBIDDEN: ${h}_{j+1}=$f$sign∫… (that is 2nd kind)''';

      case VimEquationShape.firstKindCompound:
        return '''
VIM RECIPE — FIRST KIND compound (G=$g):
  ${h}_0($outer) = 0
  R_j = ∫_$lo^$hi $g d$inner − ($f)   [replace y($inner)→${h}_j($inner), y′→d${h}_j/d$inner in G ONLY]
  ${h}_{j+1}($outer) = ${h}_j($outer) − R_j($outer)
FORBIDDEN: drop kernel/bracket; FORBIDDEN: ${h}_{j+1}=$f$sign∫…''';

      case VimEquationShape.secondKindSquaredLhs:
        final kernel = input.kernel.trim().isEmpty ? g : input.kernel.trim();
        return '''
VIM RECIPE — SQUARED LHS (${h}($outer))²:
  ${h}_0($outer) = √($f)
  Evaluate I_j = ∫_$lo^$hi $kernel with ${h}_j($inner) substituted
  (${h}_{j+1}($outer))² = $f $sign I_j  →  ${h}_{j+1}($outer) = √($f $sign I_j)
  k≥2: use binomial approximation of ${h}_j inside ∫ before integrating
FORBIDDEN: ${h}_k = √($f) $sign term outside ONE sqrt; FORBIDDEN: J symbols''';

      case VimEquationShape.secondKindCompound:
        return '''
VIM RECIPE — SECOND KIND compound (G=$g):
  ${h}_0($outer) = $f
  ${h}_{j+1}($outer) = $f $sign ∫_$lo^$hi $g d$inner
  Replace y($inner)→${h}_j($inner), y′($inner)→d${h}_j/d$inner inside G ONLY
FORBIDDEN: ∫ ${h}_j($outer) d$outer; FORBIDDEN: ∫ ${h}_j($h) d$h; FORBIDDEN: drop G''';

      case VimEquationShape.secondKindLinear:
        final gSubPrev = input.integrandWithIterate(h, 'j');
        return '''
VIM RECIPE — SECOND KIND Picard:
  ${h}_0($outer) = $f
  ${h}_{j+1}($outer) = $f $sign ∫_$lo^$hi $gSubPrev d$inner
  Substitute ${h}_j($inner), integrate $inner:$lo→$hi, simplify to $outer only
FORBIDDEN: first-kind residual ${h}_{j+1}=${h}_j−R; FORBIDDEN: spectral/Fredholm methods''';

      case VimEquationShape.secondKindCompoundLhs:
        final eqLhs = input.unknownLhs;
        return '''
VIM RECIPE — SECOND KIND (LHS = $eqLhs):
  ${h}_0($outer) consistent with $eqLhs = $f $sign ∫…
  Substitute ${h}_j($inner) inside G=$g, integrate, solve for ${h}_{j+1}($outer)''';
    }
  }

  static String phaseInstruction(
    EquationInput input, {
    required String section,
    int? k,
  }) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    if (section == 'y0') {
      if (input.isFirstKind) return 'Deliver ${h}_0($outer) = 0';
      if (input.lhsIsSquaredOnFunction) {
        return 'Deliver ${h}_0($outer) = √(${input.effectiveFx})';
      }
      return 'Deliver ${h}_0($outer) = ${input.effectiveFx}';
    }
    if (section == 'ans') {
      return 'Deliver final ${h}($outer) fully simplified — no ∫';
    }
    if (k != null) {
      final gPrev = input.integrandWithIterate(h, k - 1);
      final g = input.integralIntegrandExpression;
      final lo = input.effectiveLower;
      final hi = input.effectiveUpper;
      final inner = input.integrationArgument;
      final f = input.effectiveFx;
      final sign = input.effectiveIntegralSign == '-' ? '−' : '+';

      switch (shapeOf(input)) {
        case VimEquationShape.firstKindLinear:
          return 'y$k: R_${k - 1}=∫_$lo^$hi $gPrev d$inner−($f); ${h}_$k($outer)=${h}_{${k - 1}}($outer)−R_${k - 1}';
        case VimEquationShape.firstKindCompound:
          return 'y$k: R_${k - 1}=∫_$lo^$hi $g d$inner with ${h}_{${k - 1}} in G − ($f); ${h}_$k=${h}_{${k - 1}}−R_${k - 1}';
        case VimEquationShape.secondKindLinear:
          return 'y$k: ${h}_$k($outer) = $f $sign ∫_$lo^$hi $gPrev d$inner';
        case VimEquationShape.secondKindCompound:
          return 'y$k: ${h}_$k($outer) = $f $sign ∫_$lo^$hi $g d$inner with ${h}_{${k - 1}} in bracket';
        case VimEquationShape.secondKindSquaredLhs:
          return 'y$k: (${h}_$k)²=$f $sign ∫…; ${h}_$k=√(…); add binomial approx if $k≥2';
        case VimEquationShape.secondKindCompoundLhs:
          return 'y$k: substitute ${h}_{${k - 1}}($inner) in G; integrate; find ${h}_$k for ${input.unknownLhs}';
      }
    }
    return 'Follow VIM recipe for ##SECTION:$section';
  }

  /// One-shot prompt: ask for every phase (y0, y1…yN, ans) in this single
  /// response, instead of one call per phase. Reuses [phaseInstruction] for
  /// the per-step recipe text so the model gets the same guidance it used
  /// to get across separate calls, just laid out as one ordered request.
  static String fullSolvePrompt(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final n = input.effectiveIterations;

    final buf = StringBuffer()
      ..writeln(solveContext(input))
      ..writeln()
      ..writeln(
        '══ FULL SOLVE — output ALL ${n + 2} sections below, IN ORDER, in this ONE response ══',
      )
      ..writeln(
        'Do not stop early, do not summarize, do not skip a section — '
        'compute every iteration fully before moving to the next.',
      )
      ..writeln()
      ..writeln('##SECTION:y0')
      ..writeln('##LABEL:Initial guess')
      ..writeln(phaseInstruction(input, section: 'y0'));

    for (var k = 1; k <= n; k++) {
      buf
        ..writeln()
        ..writeln('##SECTION:y$k')
        ..writeln('Required ##LABEL sequence: $_labelSequence')
        ..writeln('Task: ${phaseInstruction(input, section: 'y$k', k: k)}')
        ..writeln(_verifyInstruction(input, k: k))
        ..writeln('End with: ${h}_$k($outer) = <simplified expression in $outer ONLY, no ∫>');
    }

    buf
      ..writeln()
      ..writeln('##SECTION:ans')
      ..writeln('##LABEL:Final Answer')
      ..writeln(phaseInstruction(input, section: 'ans'))
      ..writeln('Simplify from ${h}_$n above. Do NOT repeat y0–y$n working. No unevaluated integrals.');

    return buf.toString().trim();
  }

  /// System prompt for the single full-solve API call.
  static String phaseSystemPrompt(EquationInput input) {
    final kind = input.isFirstKind ? 'FIRST' : 'SECOND';
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final g = input.integralIntegrandExpression;
    final shape = shapeLabel(input);

    final buf = StringBuffer()
      ..writeln('You are a rigorous Volterra $kind KIND integral-equation tutor using VIM only.')
      ..writeln('Shape: $shape.')
      ..writeln()
      ..writeln('DISCIPLINE:')
      ..writeln('• Output ONLY the single ##SECTION named in the user message.')
      ..writeln('• Every section: ##LABEL: $_labelSequence then math lines.')
      ..writeln('• Plain Unicode math — NEVER LaTeX (no \\\\frac, \\\\int, x^{n}).')
      ..writeln('• Exact fractions — NEVER decimal approximations.')
      ..writeln('• The Result line must have NO unevaluated ∫.')
      ..writeln(
        '• Order every polynomial sum by ASCENDING power (lowest degree '
        'term first) in every line, including Result and Final Answer.',
      )
      ..writeln(
        '• VERIFY step is mandatory, not optional: before writing Result, plug in an '
        'actual number for $outer and re-derive that number from the ∫ numerically. '
        'If it disagrees with your symbolic Result, fix the integration — do not '
        'write a Result line you have not numerically checked.',
      )
      ..writeln()
      ..writeln(
        input.isFirstKind
            ? 'FIRST KIND: ${h}_0=0; ${h}_{n+1}=${h}_n−(∫G·${h}_n−f); NEVER ${h}=f+∫.'
            : 'SECOND KIND: ${h}_{n+1}=f±∫G·${h}_n; substitute ${h}_j($inner) inside ∫ only; NEVER ${h}_{n+1}=${h}_n−R.',
      )
      ..writeln('Integrand G=$g. Integrate term-by-term. Check arithmetic twice.');

    if (input.hasCompoundIntegrand) {
      buf.writeln(
        'Compound G: replace y($inner)→${h}_j($inner), y′→d${h}_j/d$inner inside […] ONLY — keep kernel.',
      );
    }
    if (input.lhsIsSquaredOnFunction) {
      buf.writeln(
        'Squared LHS: (${h}_k($outer))²=f±∫…; ${h}_k=√(f±∫…); ONE sqrt; binomial for k≥2.',
      );
    }
    if (input.hasFixedUpperLimit) {
      buf.writeln('Fixed upper limit: still Picard VIM — not Fredholm/spectral.');
    }

    return buf.toString().trim();
  }
}
