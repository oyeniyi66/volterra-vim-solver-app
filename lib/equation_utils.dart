/// Volterra equation family from equation layout (not y-term field alone).
enum VolterraEquationKind { first, second, unknown }

/// User-entered equation fields with validation and defaults.
class EquationInput {
  static const int defaultIterations = 3;
  static const int minIterations = 1;
  static const int maxIterations = 10;

  final String fx;
  final String kernel;
  final String yTermFirstKind;
  final String yTermSecondKind;
  final String lowerLimit;
  final String upperLimit;
  final String integrationVar;
  final int iterationCount;
  /// Custom LHS for 2nd kind, e.g. `y(x)`, `(y(x))^2`, `u(x) + 1`.
  final String unknownLhsOverride;
  /// When no y-term is filled: `'first'` or `'second'` from the kind selector.
  final String? kindHint;
  /// Free-form Volterra equation typed or pasted by the user.
  final String rawEquation;
  /// `+` or `-` before ∫ on 2nd kind (manual / OCR fields).
  final String integralSign;

  const EquationInput({
    required this.fx,
    required this.kernel,
    required this.yTermFirstKind,
    required this.yTermSecondKind,
    required this.lowerLimit,
    required this.upperLimit,
    required this.integrationVar,
    this.iterationCount = defaultIterations,
    this.unknownLhsOverride = '',
    this.kindHint,
    this.rawEquation = '',
    this.integralSign = '+',
  });

  factory EquationInput.fromRaw(
    String equation, {
    int iterationCount = defaultIterations,
  }) {
    return EquationInput(
      fx: '',
      kernel: '',
      yTermFirstKind: '',
      yTermSecondKind: '',
      lowerLimit: '',
      upperLimit: '',
      integrationVar: '',
      iterationCount: iterationCount,
      rawEquation: equation,
    );
  }

  /// Normalized copy used at solve time — matches the preview equation exactly.
  EquationInput forSolve() {
    final n = effectiveIterations;
    if (usesRawEquation) {
      return EquationInput.fromRaw(normalizedRawEquation, iterationCount: n);
    }
    return EquationInput(
      fx: fx.trim(),
      kernel: kernel.trim(),
      yTermFirstKind: yTermFirstKind.trim(),
      yTermSecondKind: yTermSecondKind.trim(),
      lowerLimit: lowerLimit.trim().isEmpty ? '0' : lowerLimit.trim(),
      upperLimit: upperLimit.trim().isEmpty ? 'x' : upperLimit.trim(),
      integrationVar: integrationVar.trim().isEmpty ? 't' : integrationVar.trim(),
      iterationCount: n,
      unknownLhsOverride: unknownLhsOverride.trim(),
      kindHint: kindHint,
      integralSign: effectiveIntegralSign,
    );
  }

  bool get usesRawEquation => rawEquation.trim().isNotEmpty;

  String get normalizedRawEquation =>
      LatexUtils.normalizeUserEquation(rawEquation);

  Map<String, dynamic> toMap() => {
        'fx': fx,
        'kernel': kernel,
        'yTermFirstKind': yTermFirstKind,
        'yTermSecondKind': yTermSecondKind,
        'lowerLimit': lowerLimit,
        'upperLimit': upperLimit,
        'integrationVar': integrationVar,
        'iterationCount': iterationCount,
        'unknownLhsOverride': unknownLhsOverride,
        'kindHint': kindHint,
        'rawEquation': rawEquation,
        'integralSign': integralSign,
      };

  factory EquationInput.fromMap(Map<String, dynamic> map) {
    return EquationInput(
      fx: map['fx'] as String? ?? '',
      kernel: map['kernel'] as String? ?? '',
      yTermFirstKind: map['yTermFirstKind'] as String? ?? '',
      yTermSecondKind: map['yTermSecondKind'] as String? ?? '',
      lowerLimit: map['lowerLimit'] as String? ?? '',
      upperLimit: map['upperLimit'] as String? ?? '',
      integrationVar: map['integrationVar'] as String? ?? '',
      iterationCount:
          (map['iterationCount'] as num?)?.toInt() ?? defaultIterations,
      unknownLhsOverride: map['unknownLhsOverride'] as String? ?? '',
      kindHint: map['kindHint'] as String?,
      rawEquation: map['rawEquation'] as String? ?? '',
      integralSign: map['integralSign'] as String? ?? '+',
    );
  }

  String get effectiveIntegralSign {
    if (usesRawEquation) {
      return EquationParser.extractIntegralSignFromEquation(normalizedRawEquation);
    }
    return integralSign == '-' ? '-' : '+';
  }

  String get effectiveLower {
    if (usesRawEquation) {
      return EquationParser.extractComponents(normalizedRawEquation)['lowerLimit'] ??
          '0';
    }
    return lowerLimit.trim().isEmpty ? '0' : lowerLimit.trim();
  }

  String get effectiveUpper {
    if (usesRawEquation) {
      return EquationParser.extractComponents(normalizedRawEquation)['upperLimit'] ??
          'x';
    }
    return upperLimit.trim().isEmpty ? 'x' : upperLimit.trim();
  }

  /// True when ∫ upper limit is a constant (e.g. 1), not the outer variable x.
  bool get hasFixedUpperLimit {
    final hi = effectiveUpper.trim();
    final outer = outerVariable.trim();
    if (hi.isEmpty || hi == outer) return false;
    if (RegExp(r'^[0-9]+(?:\.[0-9]+)?$').hasMatch(hi)) return true;
    if (hi == 'π' || hi.toLowerCase() == 'pi') return true;
    return hi.length == 1 && hi != outer;
  }

  String get effectiveVar {
    if (usesRawEquation) {
      return EquationParser.extractComponents(normalizedRawEquation)['integrationVar'] ??
          't';
    }
    return integrationVar.trim().isEmpty ? 't' : integrationVar.trim();
  }
  String get effectiveDifferential =>
      EquationParser.formatDifferential(integrationVar);

  int get effectiveIterations =>
      iterationCount.clamp(minIterations, maxIterations);

  /// Classifies from built equation shape; falls back to y-field / [kindHint].
  VolterraEquationKind get equationKind {
    if (usesRawEquation) {
      return EquationParser.classifyKind(normalizedRawEquation);
    }
    final backend = buildBackend();
    final structural = EquationParser.classifyKind(backend);
    if (structural != VolterraEquationKind.unknown) return structural;
    if (yTermFirstKind.trim().isNotEmpty) return VolterraEquationKind.first;
    if (yTermSecondKind.trim().isNotEmpty) return VolterraEquationKind.second;
    if (kindHint == 'second') return VolterraEquationKind.second;
    return VolterraEquationKind.first;
  }

  bool get isFirstKind => equationKind == VolterraEquationKind.first;
  bool get isSecondKind => equationKind == VolterraEquationKind.second;

  /// Full ∫ integrand G (kernel × bracket), e.g. `(x-t)^2[y(t)+t dy/dt+t^2]`.
  String get integralIntegrandExpression {
    if (usesRawEquation) {
      return EquationParser.integrandInsideIntegral(
            normalizedRawEquation,
            effectiveVar,
          ) ??
          '';
    }
    final k = kernel.trim();
    final y = activeYTerm;
    if (k.isEmpty) return y;
    if (y.startsWith('[')) return '$k$y';
    return '$k·$y';
  }

  /// Full ∫ integrand G with iterate ${h}_j(inner) substituted for the unknown.
  String integrandWithIterate(String h, Object j) {
    final inner = integrationArgument;
    final jLabel = j is int ? '$j' : j.toString();
    final sub = '${h}_$jLabel($inner)';
    final g = integralIntegrandExpression;
    final y = activeYTerm.trim();
    if (hasCompoundIntegrand) return g;
    if (y.isNotEmpty && g.contains(y)) {
      return g.replaceAll(y, sub);
    }
    final head = EquationParser.functionHeadFromYTerm(y);
    if (head.isNotEmpty) {
      for (final call in [y, '$head($inner)', '$head($effectiveVar)']) {
        if (call.isNotEmpty && g.contains(call)) {
          return g.replaceAll(call, sub);
        }
      }
    }
    if (g.isEmpty || g == y) return sub;
    return g;
  }

  /// ∫ contains derivatives, sums inside brackets, or multiple terms — not plain K·y(t).
  bool get hasCompoundIntegrand => EquationParser.isCompoundIntegrand(
        integralIntegrandExpression,
        innerVar: effectiveVar,
      );

  String get activeYTerm {
    if (usesRawEquation) {
      final full = EquationParser.integrandInsideIntegral(
        normalizedRawEquation,
        effectiveVar,
      );
      if (full != null && full.isNotEmpty) {
        final split = EquationParser.splitKernelAndIntegrand(full, effectiveVar);
        return split.yTerm;
      }
      return EquationParser.extractIntegrandTerm(normalizedRawEquation) ??
          'u($effectiveVar)';
    }
    final y1 = yTermFirstKind.trim();
    final y2 = yTermSecondKind.trim();
    if (y1.isNotEmpty) return y1;
    if (y2.isNotEmpty) return y2;
    return 'y($effectiveVar)';
  }

  String get outerVariable {
    if (usesRawEquation) {
      final lhs = EquationParser.extractLhsFromEquation(normalizedRawEquation);
      if (lhs != null &&
          lhs.isNotEmpty &&
          !RegExp(r'^(\\int|∫)').hasMatch(lhs.trim())) {
        final fromLhs = EquationParser.extractLhsArgument(lhs);
        if (fromLhs != null && fromLhs.isNotEmpty) return fromLhs;
      }
    }
    return effectiveUpper.length == 1 &&
            RegExp(r'^[a-zA-Z]$').hasMatch(effectiveUpper)
        ? effectiveUpper
        : 'x';
  }

  String get integrationArgument => effectiveVar;

  /// f(x) on the RHS (from fields or parsed raw equation).
  String get effectiveFx {
    final fromField = fx.trim();
    if (fromField.isNotEmpty) return fromField;
    if (usesRawEquation) {
      return EquationParser.fxFromRawEquation(normalizedRawEquation) ?? '0';
    }
    return '0';
  }

  /// Human-readable equation for live preview (no LaTeX commands).
  String buildReadable() {
    if (usesRawEquation) {
      return LatexUtils.equationToReadable(normalizedRawEquation);
    }
    final backend = buildBackend();
    return LatexUtils.equationToReadable(backend);
  }

  /// Argument of the unknown on the LHS (e.g. `s` in `(y(s))^2`).
  String get solutionVariable {
    if (usesRawEquation) {
      final lhs = EquationParser.extractLhsFromEquation(normalizedRawEquation);
      if (lhs != null &&
          lhs.isNotEmpty &&
          !RegExp(r'^(\\int|∫)').hasMatch(lhs.trim())) {
        final fromLhs = EquationParser.extractLhsArgument(lhs);
        if (fromLhs != null && fromLhs.isNotEmpty) return fromLhs;
      }
      return outerVariable;
    }
    final o = unknownLhsOverride.trim();
    if (o.isNotEmpty) {
      final fromLhs = EquationParser.extractLhsArgument(o);
      if (fromLhs != null && fromLhs.isNotEmpty) return fromLhs;
    }
    return EquationParser.outerVarFromFx(fx.trim(), fallback: outerVariable);
  }

  /// Full user LHS (never reduced to bare `u(x)` when override is compound).
  String get unknownLhs {
    if (usesRawEquation) {
      return EquationParser.extractLhsFromEquation(normalizedRawEquation) ??
          EquationParser.solutionLhs(activeYTerm, solutionVariable);
    }
    final o = unknownLhsOverride.trim();
    if (o.isNotEmpty) return o;
    return EquationParser.solutionLhs(activeYTerm, solutionVariable);
  }

  /// True when LHS is exactly `u(x)` / `y_1(x)` with no outer powers, sums, etc.
  bool get lhsIsPlain => EquationParser.isPlainFunctionLhs(unknownLhs);

  /// True when LHS is `(u(x))²` / `(u(x))^2` style.
  bool get lhsIsSquaredOnFunction =>
      EquationParser.isSquaredFunctionLhs(unknownLhs);

  /// Function form of the VIM unknown (e.g. `y(x)` when ∫…y(t)dt = f).
  String get iterateLhs =>
      EquationParser.solutionLhs(activeYTerm, solutionVariable);

  /// Symbol for VIM iterates (from y-term / integrand, not ∫ limits like `x` in ∫₀ˣ).
  String get iterateSymbol {
    final fromY = EquationParser.functionHeadFromYTerm(activeYTerm);
    if (fromY.isNotEmpty) return fromY;
    final fromLhs = EquationParser.functionHeadFromLhs(unknownLhs);
    if (fromLhs != null && fromLhs.isNotEmpty) return fromLhs;
    return 'y';
  }

  bool get hasAnyData =>
      usesRawEquation ||
      fx.trim().isNotEmpty ||
      kernel.trim().isNotEmpty ||
      yTermFirstKind.trim().isNotEmpty ||
      yTermSecondKind.trim().isNotEmpty;

  static int? parseIterationCount(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    if (n == null) return null;
    return n.clamp(minIterations, maxIterations);
  }

  String? validateIterations(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    if (n == null) return 'Iteration count must be a whole number.';
    if (n < minIterations || n > maxIterations) {
      return 'Enter iterations between $minIterations and $maxIterations.';
    }
    return null;
  }

  String? validate() {
    if (usesRawEquation) {
      if (rawEquation.trim().isEmpty) return 'Enter an equation.';
      return null;
    }
    final y1 = yTermFirstKind.trim();
    final y2 = yTermSecondKind.trim();
    if (y1.isEmpty && y2.isEmpty && kindHint == null) {
      return 'Enter a y-term, or select 1st or 2nd kind below.';
    }
    if (y1.isNotEmpty && y2.isNotEmpty) {
      return 'Fill only one y-term field — 1st or 2nd kind.';
    }
    if (fx.trim().isEmpty) {
      return 'Enter f(x), the right-hand side.';
    }
    // Kernel may be empty when K(x,t)=1 or the whole integrand is in the y-term.
    if (kernel.trim().isEmpty && y1.isEmpty && y2.isEmpty) {
      return 'Enter the kernel K(x,t) or a y-term inside the integral.';
    }
    return null;
  }

  String buildBackend() {
    if (usesRawEquation) return normalizedRawEquation;
    final y1 = yTermFirstKind.trim();
    final y2 = yTermSecondKind.trim();
    if (y1.isNotEmpty) {
      return EquationBuilder.buildBackend(
        fx: fx.trim(),
        kernel: kernel.trim(),
        yTermFirstKind: y1,
        yTermSecondKind: '',
        lowerLimit: effectiveLower,
        upperLimit: effectiveUpper,
        integrationVar: effectiveVar,
      );
    }
    if (y2.isNotEmpty) {
      return EquationBuilder.buildBackend(
        fx: fx.trim(),
        kernel: kernel.trim(),
        yTermFirstKind: '',
        yTermSecondKind: y2,
        unknownLhsOverride: unknownLhsOverride.trim(),
        lowerLimit: effectiveLower,
        upperLimit: effectiveUpper,
        integrationVar: effectiveVar,
        integralSign: effectiveIntegralSign,
      );
    }
    final y = activeYTerm;
    if (kindHint == 'second') {
      return EquationBuilder.buildBackend(
        fx: fx.trim(),
        kernel: kernel.trim(),
        yTermFirstKind: '',
        yTermSecondKind: y,
        unknownLhsOverride: unknownLhsOverride.trim(),
        lowerLimit: effectiveLower,
        upperLimit: effectiveUpper,
        integrationVar: effectiveVar,
        integralSign: effectiveIntegralSign,
      );
    }
    return EquationBuilder.buildBackend(
      fx: fx.trim(),
      kernel: kernel.trim(),
      yTermFirstKind: y,
      yTermSecondKind: '',
      lowerLimit: effectiveLower,
      upperLimit: effectiveUpper,
      integrationVar: effectiveVar,
    );
  }

  String buildLatex() {
    if (usesRawEquation) {
      return LatexUtils.equationToLatex(normalizedRawEquation);
    }
    final y1 = yTermFirstKind.trim();
    final y2 = yTermSecondKind.trim();
    if (y1.isNotEmpty) {
      return EquationBuilder.buildLatex(
        fx: fx.trim(),
        kernel: kernel.trim(),
        yTermFirstKind: y1,
        yTermSecondKind: '',
        lowerLimit: effectiveLower,
        upperLimit: effectiveUpper,
        integrationVar: effectiveVar,
      );
    }
    if (y2.isNotEmpty) {
      return EquationBuilder.buildLatex(
        fx: fx.trim(),
        kernel: kernel.trim(),
        yTermFirstKind: '',
        yTermSecondKind: y2,
        unknownLhsOverride: unknownLhsOverride.trim(),
        lowerLimit: effectiveLower,
        upperLimit: effectiveUpper,
        integrationVar: effectiveVar,
        integralSign: effectiveIntegralSign,
      );
    }
    final y = activeYTerm;
    if (kindHint == 'second') {
      return EquationBuilder.buildLatex(
        fx: fx.trim(),
        kernel: kernel.trim(),
        yTermFirstKind: '',
        yTermSecondKind: y,
        unknownLhsOverride: unknownLhsOverride.trim(),
        lowerLimit: effectiveLower,
        upperLimit: effectiveUpper,
        integrationVar: effectiveVar,
        integralSign: effectiveIntegralSign,
      );
    }
    return EquationBuilder.buildLatex(
      fx: fx.trim(),
      kernel: kernel.trim(),
      yTermFirstKind: y,
      yTermSecondKind: '',
      lowerLimit: effectiveLower,
      upperLimit: effectiveUpper,
      integrationVar: effectiveVar,
    );
  }

  static String vimIterationsRequested(int n) {
    final k = n.clamp(minIterations, maxIterations);
    return 'Running $k VIM iteration${k == 1 ? '' : 's'}…';
  }

  static String solutionReadyWithIterations(int requested) {
    final k = requested.clamp(minIterations, maxIterations);
    return '$k iteration${k == 1 ? '' : 's'} ready to view';
  }

  static String iterationCountLabel(int n) {
    final k = n.clamp(minIterations, maxIterations);
    return '$k VIM iteration${k == 1 ? '' : 's'}';
  }

  static String previewIterationsNote(int n) =>
      'VIM will run ${iterationCountLabel(n)}.';
}

/// Parsed y-term: integrand `u(t)` vs solution `u(x)`.
class YTermParts {
  final String functionHead;
  final String integrationLetter;
  final String integrand;

  const YTermParts({
    required this.functionHead,
    required this.integrationLetter,
    required this.integrand,
  });
}

/// Shared equation parsing, building, and LaTeX helpers.
class EquationPatterns {
  EquationPatterns._();

  /// LHS unknown as `u(x)`, `y_1(x)`, `R(x)`, etc. (not only `y`).
  static final secondKindStart = RegExp(
    r'^[^=+∫]*[a-zA-Z][\w^{}]*\([^)]+\)\s*=',
  );
  static final secondKindFx = RegExp(
    r'^[^=+∫]*[a-zA-Z][\w^{}]*\([^)]+\)\s*=(.+?)(?:[+\-−]∫|$)',
  );
  static final yLhsForm = RegExp(
    r'^y(?:\^[0-9]+|\^\{[^}]+\})?\s*\([^)]+\)',
    caseSensitive: false,
  );
  static final integrationLetter = RegExp(r'[a-zA-Z]');
  static final firstKindRhs = RegExp(r'=\s*([^+∫]+)$');
  static final kernelInIntegral = RegExp(r'∫[^()]*\(([^)]+)\)');
  static final rhsAfterEquals = RegExp(r'=(.+)$');
  static final yTerm = RegExp(
    r'([a-zA-Z])(\^?\d*|\^\{[^}]+\})?\(([^)]+)\)',
  );
  // Upper limit is a single letter/π or a number — never multiple letters,
  // or it swallows the next identifier (e.g. the `y` of a following bare
  // `y(t)` integrand with no kernel between the limit and the integrand).
  static final integralLimits =
      RegExp(r'∫_(\w+)\^([a-zA-Zπ]|[0-9]+(?:\.[0-9]+)?)');
  static final differentialVar = RegExp(r'd(\w+)');
  // Last alternative must try a full digit run before a single char, or a
  // two-digit exponent like x^12 splits into "^{1}" plus a stray literal
  // "2" (see solution_math.dart's repairLatexForMathTex for the same fix).
  static final latexExponent =
      RegExp(r'\^\{([^}]*)\}|\^(\()([^)]*)\)|\^([0-9]+|[^{()\s])');
  static final integralSubSup = RegExp(r'∫_([^\^]+)\^(\S+)');
  static final differentialSpacing = RegExp(r'\s+d([a-zA-Z])');
  static final bareExponent = RegExp(r'\^([0-9]+|[^{(\s])');
  static final yVarInParens = RegExp(r'\(([^)^]+)');
  static final replaceYVar = RegExp(r'\(([^)^]+)');
  static final leadingNumber = RegExp(r'^\d+[.):\s]+\s*');
  static final latexDelimiters = RegExp(r'\\?[Ll]a[Tt]e[Xx]', caseSensitive: false);
  static final multipleSpaces = RegExp(r'\s{2,}');
  static final wordSplit = RegExp(r'\s+');
  static final camelCaseGap = RegExp(r'([a-z])([A-Z])');
}

class EquationBuilder {
  EquationBuilder._();

  static String formatLatex(String input) {
    var s = input.replaceAllMapped(EquationPatterns.latexExponent, (match) {
      if (match.group(1) != null) return '^{${match.group(1)}}';
      if (match.group(3) != null) return '^{${match.group(3)}}';
      if (match.group(4) != null) return '^{${match.group(4)}}';
      return match.group(0)!;
    });
    return LatexUtils.convertSlashesToFrac(s);
  }

  /// LaTeX for user-typed LHS: keep parentheses/power structure.
  static String formatLatexLhs(String input) {
    final t = input.trim();
    if (t.isEmpty) return t;
    return LatexUtils.convertSlashesToFrac(t);
  }

  static String buildBackend({
    required String fx,
    required String kernel,
    required String yTermFirstKind,
    required String yTermSecondKind,
    String unknownLhsOverride = '',
    required String lowerLimit,
    required String upperLimit,
    required String integrationVar,
    String integralSign = '+',
  }) {
    final d = integrationVar.isNotEmpty ? integrationVar : 't';
    final lo = lowerLimit.isNotEmpty ? lowerLimit : '0';
    final hi = upperLimit.isNotEmpty ? upperLimit : 'x';
    final k = kernel.isEmpty ? 'K' : kernel;
    final kPart = k.isEmpty ? '' : '$k ';
    if (yTermFirstKind.isNotEmpty) {
      return '∫_$lo^$hi $kPart$yTermFirstKind d$d = $fx';
    }
    if (yTermSecondKind.isNotEmpty) {
      final outer =
          hi.length == 1 && RegExp(r'^[a-zA-Z]$').hasMatch(hi) ? hi : 'x';
      final lhsOverride = unknownLhsOverride.trim();
      final lhs = lhsOverride.isNotEmpty
          ? lhsOverride
          : EquationParser.solutionLhs(yTermSecondKind, outer);
      final sign = integralSign == '-' ? '-' : '+';
      return '$lhs = $fx $sign ∫_$lo^$hi $kPart$yTermSecondKind d$d';
    }
    return '∫_$lo^$hi $kPart d$d = $fx';
  }

  static String buildLatex({
    required String fx,
    required String kernel,
    required String yTermFirstKind,
    required String yTermSecondKind,
    String unknownLhsOverride = '',
    required String lowerLimit,
    required String upperLimit,
    required String integrationVar,
    String integralSign = '+',
  }) {
    final fmtKernel = formatLatex(kernel);
    final fmtFx = formatLatex(fx);
    final d = integrationVar.isNotEmpty ? integrationVar : 't';
    final lo = lowerLimit.isNotEmpty ? lowerLimit : 'a';
    final hi = upperLimit.isNotEmpty ? upperLimit : 'b';
    final kernelPart = fmtKernel.isEmpty ? '' : ' $fmtKernel';
    final pre = r'\int_{' + lo + r'}^{' + hi + r'}' + kernelPart;
    final suf = r' \, d' + d;
    if (yTermFirstKind.isNotEmpty) {
      return '$pre ${formatLatex(yTermFirstKind)}$suf = $fmtFx';
    }
    if (yTermSecondKind.isNotEmpty) {
      final outer =
          hi.length == 1 && RegExp(r'^[a-zA-Z]$').hasMatch(hi) ? hi : 'x';
      final lhsOverride = unknownLhsOverride.trim();
      final lhs = lhsOverride.isNotEmpty
          ? formatLatexLhs(lhsOverride)
          : formatLatex(EquationParser.solutionLhs(yTermSecondKind, outer));
      final sign = integralSign == '-' ? '-' : '+';
      return '$lhs = $fmtFx $sign $pre ${formatLatex(yTermSecondKind)}$suf';
    }
    return '$pre$suf = $fmtFx';
  }
}

class EquationParser {
  EquationParser._();

  static String detectType(String equation) {
    switch (classifyKind(equation)) {
      case VolterraEquationKind.first:
        return 'First Kind';
      case VolterraEquationKind.second:
        return 'Second Kind';
      case VolterraEquationKind.unknown:
        return 'Unknown';
    }
  }

  /// Structural first vs second kind (Volterra standard forms).
  static VolterraEquationKind classifyKind(String equation) {
    final eq = _normalizeForClassification(equation);
    if (!eq.contains('∫')) return VolterraEquationKind.unknown;

    final eqIdx = _topLevelEqualsIndex(eq);
    if (eqIdx < 0) {
      return _lhsStartsWithIntegral(eq)
          ? VolterraEquationKind.first
          : VolterraEquationKind.unknown;
    }

    final lhs = eq.substring(0, eqIdx);
    final rhs = eq.substring(eqIdx + 1);
    final intIdx = eq.indexOf('∫');

    if (_lhsStartsWithIntegral(lhs)) {
      return VolterraEquationKind.first;
    }

    if (_lhsIsUnknownFunction(lhs)) {
      if (rhs.contains('+∫') ||
          rhs.contains('-∫') ||
          (intIdx > eqIdx && rhs.contains('∫'))) {
        return VolterraEquationKind.second;
      }
      if (intIdx < eqIdx) {
        return VolterraEquationKind.first;
      }
      return VolterraEquationKind.second;
    }

    if (intIdx >= 0 && intIdx < eqIdx) {
      return VolterraEquationKind.first;
    }
    if (intIdx > eqIdx) {
      // f(x) = ∫ … u(t) dt (unknown only inside ∫) → first kind.
      if (!_lhsIsUnknownFunction(lhs)) {
        return VolterraEquationKind.first;
      }
      return VolterraEquationKind.second;
    }

    return VolterraEquationKind.unknown;
  }

  /// `+` or `-` immediately before ∫ on the RHS of a 2nd-kind equation.
  static String extractIntegralSignFromEquation(String equation) {
    final eq = equation.trim();
    if (eq.isEmpty) return '+';
    final eqIdx = _topLevelEqualsIndex(eq);
    final tail = eqIdx >= 0 ? eq.substring(eqIdx + 1) : eq;
    final intMatch = RegExp(r'∫|\\int').firstMatch(tail);
    if (intMatch == null || intMatch.start <= 0) return '+';
    final prefix = tail.substring(0, intMatch.start).trimRight();
    if (prefix.endsWith('-') || prefix.endsWith('−')) return '-';
    return '+';
  }

  /// OCR often reads `- ∫` as `+ ∫`; repair when the source still shows minus.
  static String repairIntegralSignInEquation(
    String equation, {
    String? ocrFx,
    String? ocrRawEquation,
  }) {
    var eq = equation.trim();
    if (eq.isEmpty) return eq;
    if (extractIntegralSignFromEquation(eq) == '-') return eq;

    final fxField = (ocrFx ?? '').trim();
    final rawBeforeNorm = (ocrRawEquation ?? '').trim();
    final shouldBeMinus = RegExp(r'-\s*∫').hasMatch(equation) ||
        RegExp(r'-\s*\\int').hasMatch(equation) ||
        RegExp(r'[−–—]\s*∫').hasMatch(rawBeforeNorm) ||
        RegExp(r'-\s*∫').hasMatch(rawBeforeNorm) ||
        RegExp(r'-\s*\\int').hasMatch(rawBeforeNorm) ||
        RegExp(r'-\s*$').hasMatch(fxField);
    if (!shouldBeMinus) return eq;

    return eq.replaceFirstMapped(
      RegExp(r'(\S)\s*\+\s*(∫|\\int)'),
      (m) => '${m.group(1)} - ${m.group(2)}',
    );
  }

  /// Fixes vision OCR: [rawEquation] is source of truth when present.
  static Map<String, String> normalizeOcrFields(Map<String, String> raw) {
    final ocrFxRaw = (raw['fx'] ?? '').trim();
    var rawEq = LatexUtils.normalizeUserEquation((raw['rawEquation'] ?? '').trim());
    rawEq = repairSplitIntegrandBrackets(
      rawEq,
      innerVar: (raw['integrationVar'] ?? '').trim().isEmpty
          ? 't'
          : (raw['integrationVar'] ?? '').trim(),
    );
    rawEq = repairIntegralSignInEquation(
      rawEq,
      ocrFx: ocrFxRaw,
      ocrRawEquation: (raw['rawEquation'] ?? '').trim(),
    );
    var fx = (raw['fx'] ?? '').trim();
    var kernel = (raw['kernel'] ?? '').trim();
    var yTerm = (raw['yTerm'] ?? '').trim();
    var unknownLhs = (raw['unknownLhs'] ?? '').trim();
    var lowerLimit = (raw['lowerLimit'] ?? '').trim();
    var upperLimit = (raw['upperLimit'] ?? '').trim();
    final intVar = (raw['integrationVar'] ?? '').trim().isEmpty
        ? 't'
        : (raw['integrationVar'] ?? '').trim();

    final limFromRaw = extractIntegralLimitsFromEquation(rawEq);
    if (limFromRaw != null) {
      lowerLimit = limFromRaw.lower;
      upperLimit = limFromRaw.upper;
    }
    if (lowerLimit.isEmpty) lowerLimit = '0';
    if (upperLimit.isEmpty) upperLimit = 'x';

    var outer = _inferOuterVariable(rawEq, unknownLhs, upperLimit);
    var integralSign = extractIntegralSignFromEquation(rawEq);

    if (rawEq.isNotEmpty) {
      final reparsed = _reparseFromRawEquation(rawEq, intVar, outer);
      if (reparsed != null) {
        if (reparsed.lhs != null && reparsed.lhs!.isNotEmpty) {
          unknownLhs = reparsed.lhs!;
        }
        if (reparsed.fx != null && reparsed.fx!.isNotEmpty) {
          fx = reparsed.fx!;
        }
        if (reparsed.kernel != null) kernel = reparsed.kernel!;
        if (reparsed.yTerm != null && reparsed.yTerm!.isNotEmpty) {
          yTerm = reparsed.yTerm!;
        }
        integralSign = reparsed.integralSign;
      }
      outer = _inferOuterVariable(rawEq, unknownLhs, upperLimit);
    }

    if (_fieldUsesOuterVarOnly(kernel, outer, intVar)) {
      if (unknownLhs.isEmpty || isPlainFunctionLhs(unknownLhs)) {
        unknownLhs = kernel;
      }
      kernel = '';
    }

    yTerm = sanitizeOcrIntegrand(yTerm, intVar, outer);

    if (kernel.isNotEmpty && _fieldUsesOuterVarOnly(kernel, outer, intVar)) {
      if (unknownLhs.isEmpty) unknownLhs = kernel;
      kernel = '';
    }

    if (yTerm.isEmpty && rawEq.isNotEmpty) {
      final integrand = _extractIntegrandFromRhs(rawEq, intVar);
      if (integrand != null && integrand.isNotEmpty) {
        final split = splitKernelAndIntegrand(integrand, intVar);
        kernel = split.kernel;
        yTerm = sanitizeOcrIntegrand(split.yTerm, intVar, outer);
      }
    }

    if (rawEq.isEmpty) {
      rawEq = assembleOcrEquation(
        lhs: unknownLhs,
        fx: fx,
        kernel: kernel,
        yTerm: yTerm,
        lowerLimit: lowerLimit,
        upperLimit: upperLimit,
        integrationVar: intVar,
        integralSign: integralSign,
        secondKind: ocrIsSecondKind(raw['equationType']) ||
            unknownLhs.isNotEmpty,
      );
    }

    return {
      ...raw,
      'fx': fx,
      'kernel': kernel,
      'yTerm': yTerm,
      'unknownLhs': unknownLhs,
      'lowerLimit': lowerLimit,
      'upperLimit': upperLimit,
      'integrationVar': intVar,
      'integralSign': integralSign,
      'rawEquation': rawEq,
    };
  }

  /// Parse a full equation into structured fields (syncs full-equation ↔ field-by-field).
  static Map<String, String> fieldsFromEquation(String equation) {
    final trimmed = equation.trim();
    if (trimmed.isEmpty) {
      return {
        'rawEquation': '',
        'fx': '',
        'kernel': '',
        'yTerm': '',
        'unknownLhs': '',
        'lowerLimit': '0',
        'upperLimit': 'x',
        'integrationVar': 't',
        'integralSign': '+',
        'equationType': '',
      };
    }
    final normalized = normalizeOcrFields({
      'rawEquation': trimmed,
      'fx': '',
      'kernel': '',
      'yTerm': '',
      'unknownLhs': '',
      'lowerLimit': '',
      'upperLimit': '',
      'integrationVar': '',
      'equationType': '',
    });
    final rawEq = normalized['rawEquation'] ?? trimmed;
    final kind = classifyKind(rawEq);
    final equationType = kind == VolterraEquationKind.second
        ? 'secondKind'
        : (kind == VolterraEquationKind.first ? 'firstKind' : '');
    return {...normalized, 'equationType': equationType};
  }

  /// Best equation string after OCR normalization (always prefer [rawEquation]).
  static String resolvedOcrEquation(Map<String, String> normalized) {
    final raw = (normalized['rawEquation'] ?? '').trim();
    if (raw.isNotEmpty) return LatexUtils.normalizeUserEquation(raw);
    final sign = (normalized['integralSign'] ?? '').trim();
    return assembleOcrEquation(
      lhs: normalized['unknownLhs'] ?? '',
      fx: normalized['fx'] ?? '',
      kernel: normalized['kernel'] ?? '',
      yTerm: normalized['yTerm'] ?? '',
      lowerLimit: normalized['lowerLimit'] ?? '0',
      upperLimit: normalized['upperLimit'] ?? 'x',
      integrationVar: normalized['integrationVar'] ?? 't',
      integralSign: sign == '-' ? '-' : '+',
      secondKind: ocrIsSecondKind(normalized['equationType']) ||
          (normalized['unknownLhs'] ?? '').trim().isNotEmpty,
    );
  }

  static ({String lower, String upper})? extractIntegralLimitsFromEquation(
    String equation,
  ) {
    final s = equation.replaceAll(' ', '');
    final start = s.indexOf('∫_');
    if (start < 0) return null;
    var i = start + 2;
    final caret = s.indexOf('^', i);
    if (caret < 0) return null;
    final lower = s.substring(i, caret);

    if (caret + 1 < s.length && s[caret + 1] == '(') {
      final end = s.indexOf(')', caret + 2);
      if (end < 0) return null;
      return (lower: lower, upper: s.substring(caret + 1, end + 1));
    }

    final upperBuf = StringBuffer();
    for (var j = caret + 1; j < s.length; j++) {
      final c = s[j];
      // A letter limit (e.g. `x`) is always a single-character variable —
      // stop immediately instead of swallowing the next identifier, e.g.
      // the `y` of a following bare integrand `y(t)` with no kernel between
      // the limit and the integrand (`∫_0^x y(t)dt` must give upper=`x`,
      // not `xy`).
      if (RegExp(r'[a-zA-Zπ]').hasMatch(c)) {
        if (upperBuf.isEmpty) upperBuf.write(c);
        break;
      }
      if (!RegExp(r'[0-9.]').hasMatch(c)) break;
      upperBuf.write(c);
    }
    final upper = upperBuf.toString();
    if (upper.isEmpty) return null;
    return (lower: lower, upper: upper);
  }

  static String _inferOuterVariable(
    String rawEq,
    String unknownLhs,
    String upperLimit,
  ) {
    final fromLhs = extractLhsFromEquation(rawEq);
    final lhs = (fromLhs ?? unknownLhs).trim();
    if (lhs.isNotEmpty) {
      final arg = extractLhsArgument(lhs);
      if (arg != null && arg.isNotEmpty) return arg;
    }
    if (upperLimit.length == 1 && RegExp(r'^[a-zA-Z]$').hasMatch(upperLimit)) {
      return upperLimit;
    }
    return 'x';
  }

  /// Cleans common OCR integrand mistakes (outer var inside ∫, spurious brackets).
  static String sanitizeOcrIntegrand(
    String raw,
    String innerVar,
    String outer,
  ) {
    var s = raw.trim();
    if (s.isEmpty) return 'u($innerVar)';

    final onlyBrackets = RegExp(r'^\[(.+)\]$').firstMatch(s);
    if (onlyBrackets != null) {
      final inner = onlyBrackets.group(1)!.trim();
      if (!isCompoundIntegrand(inner, innerVar: innerVar)) {
        s = inner;
      }
    }

    s = _stripOuterVarFromIntegrand(s, outer);

    final innerFn = RegExp(
      r'^([A-Za-z][\w^{}]*)\s*\(\s*' + RegExp.escape(innerVar) + r'\s*\)',
      caseSensitive: false,
    );
    final innerMatch = innerFn.firstMatch(s);
    if (innerMatch != null) {
      final head = innerMatch.group(1)!;
      final bareInner = '$head($innerVar)';
      if (RegExp(
        r'\(\s*[^)]*' + RegExp.escape(outer) + r'[^)]*\)',
        caseSensitive: false,
      ).hasMatch(s)) {
        return bareInner;
      }
      if (RegExp(r'\(\s*-\s*' + RegExp.escape(innerVar)).hasMatch(s)) {
        return bareInner;
      }
    }

    s = s
        .replaceAll(
          RegExp(r'\(\s*-\s*' + RegExp.escape(innerVar) + r'\s*\)'),
          '',
        )
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    if (s.isEmpty) return 'u($innerVar)';
    return s;
  }

  /// Builds a single-line equation from OCR components.
  static String assembleOcrEquation({
    required String lhs,
    required String fx,
    required String kernel,
    required String yTerm,
    required String lowerLimit,
    required String upperLimit,
    required String integrationVar,
    String integralSign = '+',
    bool secondKind = true,
  }) {
    final lo = lowerLimit.isEmpty ? '0' : lowerLimit;
    final hi = upperLimit.isEmpty ? 'x' : upperLimit;
    final d = integrationVar.isEmpty ? 't' : integrationVar;
    var y = yTerm.trim().isEmpty ? 'u($d)' : yTerm.trim();
    final k = kernel.trim();
    if (k.isNotEmpty &&
        !y.startsWith('[') &&
        isCompoundIntegrand(y, innerVar: d)) {
      y = '[$y]';
    }
    final kPart = k.isEmpty ? '' : '$k ';
    final integral = '∫_${lo}^$hi $kPart$y d$d';
    final sign = integralSign == '-' ? '-' : '+';

    if (secondKind && lhs.trim().isNotEmpty) {
      final rhs = fx.trim().isEmpty ? integral : '${fx.trim()} $sign $integral';
      return '${lhs.trim()} = $rhs';
    }
    final rhsFx = fx.trim().isEmpty ? '0' : fx.trim();
    return '$integral = $rhsFx';
  }

  static String? extractLhsFromEquation(String eq) {
    final t = eq.trim();
    if (t.isEmpty) return null;
    final idx = _topLevelEqualsIndex(t);
    if (idx <= 0) return null;
    return t.substring(0, idx).trim();
  }

  static bool _fieldUsesOuterVarOnly(String field, String outer, String inner) {
    final f = field.trim();
    if (f.isEmpty) return false;
    final hasOuter = RegExp(
      r'[A-Za-z][\w^{}]*\(\s*' + RegExp.escape(outer) + r'\s*\)',
      caseSensitive: false,
    ).hasMatch(f);
    final hasInner = RegExp(
      r'[A-Za-z][\w^{}]*\(\s*' + RegExp.escape(inner) + r'\s*\)',
      caseSensitive: false,
    ).hasMatch(f);
    return hasOuter && !hasInner;
  }

  static String _stripOuterVarFromIntegrand(String integrand, String outer) {
    var s = integrand.trim();
    if (s.isEmpty) return s;
    final outerPat = RegExp(
      r'\(\s*[A-Za-z][\w^{}]*\(\s*' +
          RegExp.escape(outer) +
          r'\s*\)[^)]*\)(?:\^?\{?\d+\}?|²|³)?',
      caseSensitive: false,
    );
    s = s.replaceAll(outerPat, '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    s = s.replaceAll(RegExp(r'^\+\s*|\s+\+$'), '').trim();
    return s;
  }

  static ({
    String? lhs,
    String? fx,
    String? kernel,
    String? yTerm,
    String integralSign,
  })? _reparseFromRawEquation(String rawEq, String innerVar, String outer) {
    final eq = rawEq.trim();
    if (eq.isEmpty) return null;

    final lhs = extractLhsFromEquation(eq);
    final eqIdx = _topLevelEqualsIndex(eq);
    if (eqIdx < 0) return null;

    var rhs = eq.substring(eqIdx + 1).trim();
    final intToken = RegExp(r'∫|\\int').firstMatch(rhs);
    if (intToken == null) {
      return (lhs: lhs, fx: rhs, kernel: '', yTerm: null, integralSign: '+');
    }

    var integralSign = extractIntegralSignFromEquation(eq);
    var beforeInt = rhs.substring(0, intToken.start).trim();
    beforeInt = beforeInt
        .replaceAll(RegExp(r'^\+\s*'), '')
        .replaceAll(RegExp(r'\s*\+\s*$'), '')
        .trim();
    if (beforeInt.endsWith('-') || beforeInt.endsWith('−')) {
      integralSign = '-';
      beforeInt = beforeInt.substring(0, beforeInt.length - 1).trim();
    }
    final fxPart = beforeInt.trim();

    final integrand = _extractIntegrandFromRhs(eq, innerVar);
    if (integrand == null || integrand.isEmpty) {
      return (
        lhs: lhs,
        fx: fxPart.isEmpty ? beforeInt : fxPart,
        kernel: null,
        yTerm: null,
        integralSign: integralSign,
      );
    }

    final split = splitKernelAndIntegrand(integrand, innerVar);
    return (
      lhs: lhs,
      fx: fxPart.isEmpty ? '0' : fxPart,
      kernel: split.kernel,
      yTerm: split.yTerm,
      integralSign: integralSign,
    );
  }

  /// Text inside ∫ … d(innerVar) (kernel × integrand template).
  static String? integrandInsideIntegral(String eq, String innerVar) =>
      integrandFromEquation(eq, innerVar);

  /// ∫ integrand for first kind (LHS) or second kind (RHS).
  static String? integrandFromEquation(String eq, String innerVar) {
    if (classifyKind(eq) == VolterraEquationKind.first) {
      return _extractIntegrandFromLhs(eq, innerVar) ??
          _extractIntegrandFromIntegralExpr(eq, innerVar);
    }
    return _extractIntegrandFromRhs(eq, innerVar) ??
        _extractIntegrandFromIntegralExpr(eq, innerVar);
  }

  static bool isCompoundIntegrand(
    String integrand, {
    String innerVar = 't',
  }) {
    final g = integrand.trim().toLowerCase();
    if (g.isEmpty) return false;
    final iv = innerVar.toLowerCase();
    if (RegExp(r'd\s*' + RegExp.escape(iv) + r'\s*\(').hasMatch(g)) {
      return true;
    }
    if (RegExp(r"['′]|dy\s*\(|d[a-z]\s*\(").hasMatch(g)) return true;
    if (g.contains('[') && (g.contains('+') || g.contains('-'))) return true;
    if (RegExp(r'\+').hasMatch(g) && RegExp(r'd[a-zA-Z]').hasMatch(g)) {
      return true;
    }
    return false;
  }

  /// VIM methodology block for ∫ K·[y + t y' + …] style integrands.
  static String compoundIntegrandVimMethodology(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final lo = input.effectiveLower;
    final hi = input.effectiveUpper;
    final f = input.effectiveFx;
    final g = input.integralIntegrandExpression;
    final sign = input.effectiveIntegralSign;
    return '''
═══════════════════════════════════════════════════════
MANDATORY METHOD — COMPOUND ∫ INTEGRAND (derivatives / sums)
═══════════════════════════════════════════════════════
Equation: ${input.unknownLhs} = $f $sign ∫_{$lo}^{$hi} $g d$inner

VIM (second kind, linear $h($outer)) — NEVER change this structure:
• ${h}_{n+1}($outer) = $f + ∫_{$lo}^{$hi} $g d$inner
• In the integrand ONLY: replace $h($inner) → ${h}_n($inner)
• Replace d$h($inner)/d$inner (or $h'($inner)) → d${h}_n($inner)/d$inner
• Keep every other factor ($inner, $inner^2, kernel powers) EXACTLY as in the equation
• Integrate with respect to $inner only; limits $lo → $hi (usually 0 → $outer)

FORBIDDEN (wrong — will fail verification):
• ∫_{$lo}^{$hi} ${h}_n($outer) d$outer or ∫ ${h}_n($h) d$h
• Dropping the kernel or bracket — must keep full $g after substitution
• Using ${h}_{n-1}($outer) inside ∫ (must be ${h}_{n-1}($inner))
• Writing ${h}_k($outer)=${h}_{k-1}($inner) as the iterate line — that belongs INSIDE the ∫ only
• Unevaluated ∫, placeholders (·s, "illustrative", \\text{Repeat}), or (a)/(b) fractions in ##SECTION:ans

ARITHMETIC (check every ∫):
• ∫_{$lo}^{$hi} t^n d$inner = \\frac{$hi^{n+1}}{n+1}; factor x^a out of ∫_{$lo}^{$hi} x^a t^b d$inner
• After expanding ($outer-$inner)^2, integrate term-by-term; combine like powers of $outer exactly
• Use \\frac{p}{q} for every fraction — never (p)/(q) or inline p/q

Example for ${h}_0($inner)=$f with $g=(x-t)^2[y(t)+t y'(t)+t^2]:
  ${h}_0($inner)=t^3+2t, ${h}_0'($inner)=3t^2+2 → bracket=4t^3+t^2+4t
  ${h}_1($outer)=$f+∫_{$lo}^{$hi}(x-t)^2(4t^3+t^2+4t)d$inner
  =$f+\\frac{1}{15}$outer^6+\\frac{1}{30}$outer^5+\\frac{1}{3}$outer^4 (verify coefficients)
═══════════════════════════════════════════════════════''';
  }

  @Deprecated('Use fxFromRawEquation')
  static String? fxFromRawSecondKind(String eq) => fxFromRawEquation(eq);

  /// f(x) for first kind (RHS) or second kind (non-integral part).
  static String? fxFromRawEquation(String eq) {
    final kind = classifyKind(eq);
    if (kind == VolterraEquationKind.first) {
      final idx = _topLevelEqualsIndex(eq.trim());
      if (idx >= 0 && idx < eq.trim().length - 1) {
        return eq.substring(idx + 1).trim();
      }
    }
    return fieldsFromEquation(eq)['fx'];
  }

  /// `t` from `∫…(x-t)^2[…dy(t)/dt…] dt` — trailing `d·` only, not `dy` inside.
  static String? trailingIntegralDifferentialVar(String eq) {
    final intMatch = RegExp(r'∫|\\int').firstMatch(eq);
    if (intMatch == null) return null;

    var after = eq.substring(intMatch.end);
    after = after.replaceFirst(
      RegExp(r'(?:_\{[^}]+\}\^\{[^}]+\}|_[^\s^]+\^[^\s]+|\s)'),
      '',
    );

    final m = RegExp(
      r'd\s*([a-zA-Z])(?![a-zA-Z0-9_])\s*$',
    ).firstMatch(after.trim());
    return m?.group(1);
  }

  static String? _extractIntegrandFromLhs(String eq, String innerVar) {
    final eqIdx = _topLevelEqualsIndex(eq.trim());
    if (eqIdx <= 0) return null;
    final lhs = eq.substring(0, eqIdx).trim();
    if (!RegExp(r'∫|\\int').hasMatch(lhs)) return null;
    return _integrandAfterIntegralToken(lhs, eq, innerVar);
  }

  /// Fallback: first ∫ in equation (handles `… dt = f` on first kind).
  static String? _extractIntegrandFromIntegralExpr(String eq, String innerVar) {
    final intMatch = RegExp(r'∫|\\int').firstMatch(eq);
    if (intMatch == null) return null;
    return _integrandAfterIntegralToken(
      eq.substring(intMatch.start),
      eq,
      innerVar,
    );
  }

  static String? _integrandAfterIntegralToken(
    String integralExpr,
    String fullEq,
    String innerVar,
  ) {
    final intMatch = RegExp(r'∫|\\int').firstMatch(integralExpr);
    if (intMatch == null) return null;

    var after = integralExpr.substring(intMatch.end);
    after = after.replaceFirst(
      RegExp(r'(?:_\{[^}]+\}\^\{[^}]+\}|_[^\s^]+\^[^\s]+|\s)'),
      '',
    );

    final trimmed = after.trim();
    var iv = innerVar.trim();
    if (iv.isEmpty) {
      iv = trailingIntegralDifferentialVar(fullEq) ?? 't';
    }
    var dEnd = RegExp(
      r'd\s*' + RegExp.escape(iv) + r'(?![a-zA-Z0-9_])(?:\s*=|\s*$)',
    ).firstMatch(trimmed);
    if (dEnd == null) {
      final auto = trailingIntegralDifferentialVar(fullEq);
      if (auto != null && auto != iv) {
        iv = auto;
        dEnd = RegExp(
          r'd\s*' + RegExp.escape(iv) + r'(?![a-zA-Z0-9_])(?:\s*=|\s*$)',
        ).firstMatch(trimmed);
      }
    }
    // Use the terminal d(innerVar) only — not dy/dt inside the integrand.
    final terminalD = RegExp(
      r'd\s*' + RegExp.escape(iv) + r'(?![a-zA-Z0-9_])(?:\s*=|\s*$)',
    );
    RegExpMatch? lastD;
    for (final m in terminalD.allMatches(trimmed)) {
      lastD = m;
    }
    if (lastD != null && lastD.start > 0) {
      return trimmed.substring(0, lastD.start).trim();
    }
    if (dEnd == null || dEnd.start <= 0) return null;
    return trimmed.substring(0, dEnd.start).trim();
  }

  /// OCR often closes `[` after `y(t)` only: `K[y(t)] + t dy/dt + …` → `K[y(t) + t dy/dt + …]`.
  static String repairSplitIntegrandBrackets(
    String eq, {
    String innerVar = 't',
  }) {
    if (!eq.contains('[') ||
        (!eq.contains('∫') && !eq.contains(r'\int'))) {
      return eq;
    }
    final iv = RegExp.escape(innerVar.trim().isEmpty ? 't' : innerVar.trim());
    final pattern = RegExp(
      r'(\([^)]+\)(?:\s*\^\s*\{?\d+\}?)?)\s*'
      r'\[([^\]]+)\]\s*'
      r'(\+.+)\s+d\s*' +
          iv +
          r'(?![a-zA-Z0-9_])(?=\s*=|\s*$)',
      caseSensitive: false,
    );
    return eq.replaceAllMapped(pattern, (m) {
      final tail = m.group(3)!.trim();
      if (!RegExp(
        r'dy|d\s*[a-zA-Z]\s*\(|' + iv + r'(?:\^|\*)|/\s*d',
        caseSensitive: false,
      ).hasMatch(tail)) {
        return m.group(0)!;
      }
      final head = m.group(2)!.trim();
      return '${m.group(1)}[$head $tail] d${innerVar.trim().isEmpty ? 't' : innerVar.trim()}';
    });
  }

  static String? _extractIntegrandFromRhs(String eq, String innerVar) {
    final eqIdx = _topLevelEqualsIndex(eq.trim());
    if (eqIdx < 0) return null;
    final rhs = eq.substring(eqIdx + 1);
    final intMatch = RegExp(r'∫|\\int').firstMatch(rhs);
    if (intMatch == null) return null;
    final iv = innerVar.trim().isEmpty
        ? (trailingIntegralDifferentialVar(eq) ?? 't')
        : innerVar.trim();
    return _integrandAfterIntegralToken(rhs.substring(intMatch.start), eq, iv);
  }

  /// Split ∫ integrand into K(x,t) factor and y-term (brackets preserved).
  static ({String kernel, String yTerm}) splitKernelAndIntegrand(
    String integrand,
    String innerVar,
  ) {
    var s = integrand.trim();
    if (s.isEmpty) return (kernel: '', yTerm: 'y($innerVar)');

    if (s.startsWith('[')) {
      return (kernel: '', yTerm: s);
    }

    final bracketAt = s.indexOf('[');
    if (bracketAt > 0) {
      var k = s.substring(0, bracketAt).trim();
      k = k.replaceAll(RegExp(r'\s*\*\s*$'), '').trim();
      return (kernel: k, yTerm: s.substring(bracketAt).trim());
    }

    final innerFn = RegExp(
      r'[A-Za-z][\w^{}]*\(\s*' + RegExp.escape(innerVar) + r'\s*\)',
      caseSensitive: false,
    ).firstMatch(s);
    if (innerFn != null && innerFn.start == 0) {
      return (kernel: '', yTerm: s);
    }
    if (innerFn != null && innerFn.start > 0) {
      var k = s.substring(0, innerFn.start).trim();
      if (k == '(' || k.isEmpty) {
        return (kernel: '', yTerm: s);
      }
      k = k.replaceAll(RegExp(r'\s*\*\s*$'), '').trim();
      return (kernel: k, yTerm: s.substring(innerFn.start).trim());
    }

    return (kernel: '', yTerm: s);
  }

  /// OCR / image: prefer [rawEquation], else [equationType] + components.
  static VolterraEquationKind resolveKindFromOcr({
    String? rawEquation,
    String? equationType,
    required String fx,
    required String kernel,
    required String yTerm,
    required String lowerLimit,
    required String upperLimit,
    required String integrationVar,
  }) {
    if (rawEquation != null && rawEquation.trim().isNotEmpty) {
      final k = classifyKind(rawEquation);
      if (k != VolterraEquationKind.unknown) return k;
    }

    final innerVar =
        integrationVar.trim().isEmpty ? 't' : integrationVar.trim();
    final hi = upperLimit.trim().isEmpty ? 'x' : upperLimit.trim();
    final y = yTerm.trim().isEmpty ? 'y($innerVar)' : yTerm.trim();

    final firstProbe = EquationBuilder.buildBackend(
      fx: fx.trim(),
      kernel: kernel.trim(),
      yTermFirstKind: y,
      yTermSecondKind: '',
      lowerLimit: lowerLimit.trim().isEmpty ? '0' : lowerLimit.trim(),
      upperLimit: hi,
      integrationVar: innerVar,
    );
    final secondProbe = EquationBuilder.buildBackend(
      fx: fx.trim(),
      kernel: kernel.trim(),
      yTermFirstKind: '',
      yTermSecondKind: y,
      lowerLimit: lowerLimit.trim().isEmpty ? '0' : lowerLimit.trim(),
      upperLimit: hi,
      integrationVar: innerVar,
    );

    final yParts = parseYTerm(y);
    final outer = hi.length == 1 && RegExp(r'^[a-zA-Z]$').hasMatch(hi) ? hi : 'x';
    final yUsesOuter =
        yParts != null && yParts.integrationLetter.toLowerCase() == outer.toLowerCase();
    final yUsesInner = yParts != null &&
        yParts.integrationLetter.toLowerCase() == innerVar.toLowerCase();

    if (yUsesOuter && !yUsesInner) {
      return VolterraEquationKind.second;
    }

    final ocrSecond = ocrIsSecondKind(equationType);
    final ocrFirst = ocrIsFirstKind(equationType);

    if (ocrFirst && !ocrSecond) return VolterraEquationKind.first;
    if (ocrSecond && !ocrFirst) return VolterraEquationKind.second;

    final firstScore = _kindStructureScore(firstProbe, preferFirst: true);
    final secondScore = _kindStructureScore(secondProbe, preferFirst: false);
    if (secondScore > firstScore) return VolterraEquationKind.second;
    if (firstScore > secondScore) return VolterraEquationKind.first;

    return classifyKind(firstProbe) == VolterraEquationKind.second
        ? VolterraEquationKind.second
        : VolterraEquationKind.first;
  }

  static int _kindStructureScore(String backend, {required bool preferFirst}) {
    final k = classifyKind(backend);
    if (preferFirst && k == VolterraEquationKind.first) return 2;
    if (!preferFirst && k == VolterraEquationKind.second) return 2;
    return 0;
  }

  static String _normalizeForClassification(String equation) {
    var s = equation.trim();
    if (s.isEmpty) return s;
    s = LatexUtils.clean(s);
    s = s.replaceAll(RegExp(r'\s+'), '');
    s = s.replaceAll(r'\int', '∫');
    s = s.replaceAllMapped(
      RegExp(r'\\int_\{([^}]+)\}\^\{([^}]+)\}'),
      (m) => '∫_${m.group(1)}^${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(r'\\int_([0-9a-zA-Z]+)\^([0-9a-zA-Z]+)'),
      (m) => '∫_${m.group(1)}^${m.group(2)}',
    );
    return s;
  }

  static int _topLevelEqualsIndex(String s) {
    var depth = 0;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(') {
        depth++;
      } else if (c == ')') {
        depth = depth > 0 ? depth - 1 : 0;
      } else if (c == '=' && depth == 0) {
        if (i > 0 && '<>!:'.contains(s[i - 1])) continue;
        if (i + 1 < s.length && s[i + 1] == '=') continue;
        return i;
      }
    }
    return -1;
  }

  static bool _lhsStartsWithIntegral(String lhs) {
    var t = lhs.trim();
    t = t.replaceFirst(RegExp(r'^[+\-]?\d*\.?\d*'), '');
    return t.startsWith('∫');
  }

  /// `u(x)`, `y_1(t)`, `λ y(x)` on LHS — not an integral expression.
  static bool _lhsIsUnknownFunction(String lhs) {
    if (lhs.contains('∫')) return false;
    return RegExp(r'[a-zA-Z][\w^{}]*\([^)]+\)').hasMatch(lhs);
  }

  static Map<String, String> extractComponents(String eq) {
    final result = <String, String>{
      'kernel': '',
      'fx': '',
      'yTerm': 'y(t)',
      'lowerLimit': '0',
      'upperLimit': 'x',
      'integrationVar': 't',
    };

    final clean = eq.replaceAll(' ', '');

    final kernelMatch = EquationPatterns.kernelInIntegral.firstMatch(clean);
    if (kernelMatch != null) result['kernel'] = kernelMatch.group(1)!;

    if (EquationPatterns.secondKindStart.hasMatch(clean)) {
      final fxMatch = EquationPatterns.secondKindFx.firstMatch(clean);
      if (fxMatch != null) result['fx'] = fxMatch.group(1)!;
    } else if (clean.contains('∫')) {
      // First kind: f(x) is the RHS after the last top-level '='
      final idx = clean.lastIndexOf('=');
      if (idx >= 0 && idx < clean.length - 1) {
        result['fx'] = clean.substring(idx + 1).trim();
      }
    } else {
      final fxMatch = EquationPatterns.firstKindRhs.firstMatch(clean);
      if (fxMatch != null) {
        result['fx'] = fxMatch.group(1)!;
      } else {
        final fallback = EquationPatterns.rhsAfterEquals.firstMatch(clean);
        if (fallback != null) result['fx'] = fallback.group(1)!;
      }
    }

    final integrand = extractIntegrandTerm(eq);
    if (integrand != null) {
      result['yTerm'] = integrand;
    }

    final limMatch = EquationPatterns.integralLimits.firstMatch(clean);
    if (limMatch != null) {
      result['lowerLimit'] = limMatch.group(1)!;
      result['upperLimit'] = limMatch.group(2)!;
    }

    final trailingVar = trailingIntegralDifferentialVar(eq);
    if (trailingVar != null) {
      result['integrationVar'] = trailingVar;
    } else {
      final dVarMatch = EquationPatterns.differentialVar.firstMatch(clean);
      if (dVarMatch != null) result['integrationVar'] = dVarMatch.group(1)!;
    }

    return result;
  }

  /// Integrand inside ∫ … d· (not the LHS), e.g. `u(t)` from `u(x)=...+∫...u(t)dt`.
  static String? extractIntegrandTerm(String equation) {
    final clean = equation.replaceAll(' ', '');
    final intIdx = clean.indexOf('∫');
    if (intIdx < 0) {
      final m = EquationPatterns.yTerm.firstMatch(clean);
      return m == null ? null : _formatYTermMatch(m);
    }
    final tail = clean.substring(intIdx);
    final dVar = trailingIntegralDifferentialVar(equation) ??
        EquationPatterns.differentialVar
            .allMatches(tail)
            .lastOrNull
            ?.group(1);
    if (dVar == null) return null;
    final dEnd = RegExp(
      r'd\s*' + RegExp.escape(dVar) + r'(?![a-zA-Z0-9_])(?:\s*=|\s*$)',
    ).firstMatch(tail);
    if (dEnd == null) return null;
    final intBody = tail.substring(0, dEnd.start);
    final matches = EquationPatterns.yTerm.allMatches(intBody).toList();
    if (matches.isEmpty) return null;
    return _formatYTermMatch(matches.last);
  }

  static String _formatYTermMatch(RegExpMatch m) {
    final letter = m.group(1)!;
    final pow = m.group(2);
    final arg = m.group(3)!;
    return (pow != null && pow.isNotEmpty) ? '$letter$pow($arg)' : '$letter($arg)';
  }

  /// Parses y-term, e.g. `u(t)` or `u(t^2)` → head `u`, letter `t`, integrand `u(t^2)`.
  static YTermParts? parseYTerm(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    final m = RegExp(
      r'^([a-zA-Z](?:\^[0-9]+|\^\{[^}]+\})?)\s*\(([^)]+)\)',
      caseSensitive: false,
    ).firstMatch(t);
    if (m == null) return null;
    final head = m.group(1)!;
    final letter = extractIntegrationVariable(t) ?? 't';
    return YTermParts(
      functionHead: head,
      integrationLetter: letter,
      integrand: t,
    );
  }

  /// Solution LHS: `u(x)` when y-term is `u(t)` and outer variable is `x`.
  static String solutionLhs(String yTerm, String outerVar) {
    final p = parseYTerm(yTerm);
    if (p == null) return 'y($outerVar)';
    return '${p.functionHead}($outerVar)';
  }

  @Deprecated('Use solutionLhs(yTerm, outerVar)')
  static String secondKindLhs(String yTerm) => solutionLhs(yTerm, 'x');

  /// Integration variable: single letter inside y(...), e.g. `t` from `y(t²)`.
  static String? extractIntegrationVariable(String yTerm) {
    final inner =
        EquationPatterns.yVarInParens.firstMatch(yTerm)?.group(1)?.trim();
    if (inner == null || inner.isEmpty) return null;
    final one = inner.replaceAll(RegExp(r'[^a-zA-Z]'), '');
    if (one.length == 1) return one;
    return EquationPatterns.integrationLetter.firstMatch(inner)?.group(0);
  }

  @Deprecated('Use extractIntegrationVariable')
  static String? extractYVariable(String yTerm) =>
      extractIntegrationVariable(yTerm);

  static String replaceIntegrationVariable(String yTerm, String newVar) {
    final old = extractIntegrationVariable(yTerm);
    if (old == null || old.isEmpty) {
      return yTerm.replaceFirstMapped(
        EquationPatterns.replaceYVar,
        (_) => '($newVar',
      );
    }
    return yTerm.replaceFirstMapped(EquationPatterns.replaceYVar, (m) {
      final inner = m.group(1) ?? '';
      if (inner.trim() == old) return '($newVar';
      if (inner.startsWith(old)) {
        return '($newVar${inner.substring(old.length)}';
      }
      return '(${inner.replaceFirst(RegExp('^$old'), newVar)})';
    });
  }

  static String replaceYVariable(String yTerm, String newVar) =>
      replaceIntegrationVariable(yTerm, newVar);

  static bool isFirstKind(String equation) =>
      classifyKind(equation) == VolterraEquationKind.first;

  static bool isSecondKind(String equation) =>
      classifyKind(equation) == VolterraEquationKind.second;

  /// Normalizes OCR/API equation type strings.
  static bool ocrIsSecondKind(String? raw) {
    final t = (raw ?? '').toLowerCase().replaceAll(' ', '').replaceAll('-', '');
    return t.contains('second') || t == '2' || t.contains('2nd');
  }

  static bool ocrIsFirstKind(String? raw) {
    final t = (raw ?? '').toLowerCase().replaceAll(' ', '').replaceAll('-', '');
    return t.contains('first') || t == '1' || t.contains('1st');
  }

  static String integrationVariableLetter(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return 't';
    return EquationPatterns.integrationLetter.firstMatch(t)?.group(0) ?? 't';
  }

  /// Differential after `d` in ∫… (keeps powers), e.g. `t²` → `t^{2}`.
  static String formatDifferential(String raw) {
    var t = raw.trim();
    if (t.isEmpty) return 't';
    // Basic normalization for common unicode superscripts.
    const map = {
      '⁰': '^0',
      '¹': '^1',
      '²': '^2',
      '³': '^3',
      '⁴': '^4',
      '⁵': '^5',
      '⁶': '^6',
      '⁷': '^7',
      '⁸': '^8',
      '⁹': '^9',
    };
    for (final e in map.entries) {
      t = t.replaceAll(e.key, e.value);
    }
    t = t.replaceAllMapped(RegExp(r'\^(\d+)'), (m) => '^{${m.group(1)}}');
    return t;
  }

  static String functionHeadFromYTerm(String yTerm) {
    final p = parseYTerm(yTerm);
    return p?.functionHead ?? 'y';
  }

  /// First function name in a user LHS, e.g. `(u(x))²` → `u`.
  /// Returns null for integral LHS (`∫_0^x …`) — use [functionHeadFromYTerm] instead.
  static String? functionHeadFromLhs(String lhs) {
    final t = lhs.trim();
    if (t.isEmpty) return null;
    if (RegExp(r'^(\\int|∫)').hasMatch(t)) return null;
    final m = RegExp(r'([A-Za-z](?:_\{?[0-9]+\}?|[0-9]+)?)\s*\(').firstMatch(t);
    return m?.group(1);
  }

  /// Whether LHS is exactly one function of one argument (e.g. `u(x)`), with no
  /// outer powers, coefficients, or sums — not `(u(x))²` or `2u(x)+1`.
  static bool isPlainFunctionLhs(String lhs) {
    final t = lhs.trim();
    if (t.isEmpty) return true;
    if (RegExp(r'[²³⁴⁵⁶⁷⁸⁹⁰¹]|\^|[+*]|=').hasMatch(t)) return false;
    if (t.contains('+')) return false;
    if (t.length > 1 && t.substring(1).contains('-')) return false;
    if (RegExp(r'^\s*\d').hasMatch(t)) return false;
    if (RegExp(r'^\s*\(').hasMatch(t)) return false;
    return RegExp(
      r'^[A-Za-z](?:_\{?[0-9]+\}?|[0-9]+)?\s*\([^)]+\)\s*$',
    ).hasMatch(t);
  }

  /// `(u(x))²`, `(u(x))^2`, `(u(x))^{2}` — squared outer power on a function call.
  static bool isSquaredFunctionLhs(String lhs) {
    final compact = lhs.trim().replaceAll(RegExp(r'\s+'), '');
    return RegExp(
      r'^\([A-Za-z][\w]*\([^)]+\)\)(?:\^?\{?2\}?|²)$',
      caseSensitive: false,
    ).hasMatch(compact);
  }

  static String _compactLhs(String s) =>
      s.trim().replaceAll(RegExp(r'\s+'), '').toLowerCase();

  /// (h(x))² = rhs  →  h(x) = … without double √ when RHS already has √.
  static String _sqrtPowerAnswer(String head, String outer, String rhs) {
    var r = rhs.trim();
    r = r.replaceFirst(RegExp(r'^=\s*'), '');
    if (RegExp(r'^\\sqrt\{|^√').hasMatch(r)) {
      return '$head($outer) = $r';
    }
    final escH = RegExp.escape(head);
    if (RegExp('^$escH\\s*\\(\\s*' + RegExp.escape(outer) + r'\s*\)')
        .hasMatch(r)) {
      return '$head($outer) = $r';
    }
    return '$head($outer) = \\sqrt{$rhs}';
  }

  static int? _unicodePowerToInt(String? ch) {
    if (ch == null || ch.isEmpty) return null;
    const map = {'²': 2, '³': 3, '⁴': 4, '⁵': 5, '⁶': 6};
    return map[ch] ?? int.tryParse(ch);
  }

  /// Rewrites a final-answer line so the unknown is **h(outer) = …** for any compound user LHS.
  static String convertAnswerToFunctionForm({
    required String userLhs,
    required String answerLine,
    required String functionHead,
    required String outerVar,
    String innerVar = 't',
  }) {
    var s = answerLine.trim();
    if (s.isEmpty) return answerLine;

    final eq = _topLevelEqualsIndex(s);
    if (eq < 0) return answerLine;

    var lhsAns = s.substring(0, eq).trim();
    var rhs = s.substring(eq + 1).trim();
    if (rhs.isEmpty) return answerLine;

    final h = functionHead.trim();
    final outer = outerVar.trim();
    final inner = innerVar.trim();
    if (h.isEmpty || outer.isEmpty) return answerLine;

    final escH = RegExp.escape(h);
    final escO = RegExp.escape(outer);
    final escI = RegExp.escape(inner);

    // Model used outer variable as iterate: x(t) = … → y(x) = …
    if (outer != h &&
        RegExp('^$escO\\s*\\(\\s*$escI\\s*\\)\\s*\$').hasMatch(lhsAns)) {
      rhs = _replaceInnerVarWithOuter(rhs, inner, outer);
      return '$h($outer) = $rhs';
    }

    // Already h(outer) = …
    if (RegExp('^$escH\\s*\\(\\s*$escO\\s*\\)\\s*=').hasMatch(lhsAns) &&
        !RegExp(r'^\s*\(\s*' + escH).hasMatch(lhsAns)) {
      return s;
    }

    if (isPlainFunctionLhs(userLhs)) return s;

    final userC = _compactLhs(userLhs);
    final ansC = _compactLhs(lhsAns);

    // Model echoed compound LHS — invert using the user's LHS shape.
    final inverted = _invertCompoundLhsRhs(
      userLhs: userLhs,
      userCompact: userC,
      rhs: rhs,
      head: h,
      outer: outer,
    );
    if (inverted != null) return inverted;

    // Answer LHS matches user compound form literally.
    if (ansC == userC || ansC.contains(userC) || userC.contains(ansC)) {
      final fallback = _invertCompoundLhsRhs(
        userLhs: userLhs,
        userCompact: userC,
        rhs: rhs,
        head: h,
        outer: outer,
      );
      if (fallback != null) return fallback;
      return '$h($outer) = $rhs';
    }

    return s;
  }

  static String _replaceInnerVarWithOuter(
    String expr,
    String inner,
    String outer,
  ) {
    if (inner.isEmpty || outer.isEmpty || inner == outer) return expr;
    return expr.replaceAllMapped(
      RegExp('(?<![A-Za-z])' + RegExp.escape(inner) + r'(?![A-Za-z0-9_])'),
      (_) => outer,
    );
  }

  static String? _invertCompoundLhsRhs({
    required String userLhs,
    required String userCompact,
    required String rhs,
    required String head,
    required String outer,
  }) {
    final t = userLhs.replaceAll(RegExp(r'\s+'), '');
    final escH = RegExp.escape(head);
    final escO = RegExp.escape(outer);

    // (h(outer))^n  or  (h(outer))²
    final powWrapped = RegExp(
      r'^\(\s*' +
          escH +
          r'\s*\(\s*' +
          escO +
          r'\s*\)\s*\)\s*(?:\^\{?\s*(\d+)\s*\}?|\^(\d)|([²³⁴⁵⁶]))\s*$',
      caseSensitive: false,
    ).firstMatch(t);
    if (powWrapped != null) {
      final n = int.tryParse(powWrapped.group(1) ?? '') ??
          int.tryParse(powWrapped.group(2) ?? '') ??
          _unicodePowerToInt(powWrapped.group(3));
      if (n == 2) return _sqrtPowerAnswer(head, outer, rhs);
      if (n == 3) return '$head($outer) = \\sqrt[3]{$rhs}';
      if (n != null && n > 1) return '$head($outer) = \\sqrt[$n]{$rhs}';
    }

    // h(outer)^n  (no outer parens)
    final powBare = RegExp(
      '^$escH\\s*\\(\\s*$escO\\s*\\)\\s*(?:\\^\\{?\\s*(\\d+)\\s*\\}?|\\^(\\d)|([²³⁴⁵⁶]))\\s*\$',
      caseSensitive: false,
    ).firstMatch(t);
    if (powBare != null) {
      final n = int.tryParse(powBare.group(1) ?? '') ??
          int.tryParse(powBare.group(2) ?? '') ??
          _unicodePowerToInt(powBare.group(3));
      if (n == 2) return _sqrtPowerAnswer(head, outer, rhs);
      if (n == 3) return '$head($outer) = \\sqrt[3]{$rhs}';
      if (n != null && n > 1) return '$head($outer) = \\sqrt[$n]{$rhs}';
    }

    // k * h(outer)
    final coef = RegExp(
      r'^(\d+(?:\.\d+)?)\s*\*?\s*' + escH + r'\s*\(\s*' + escO + r'\s*\)\s*$',
    ).firstMatch(t);
    if (coef != null) {
      return '$head($outer) = \\frac{$rhs}{${coef.group(1)!}}';
    }

    // h(outer) * k
    final coefPost = RegExp(
      '^$escH\\s*\\(\\s*$escO\\s*\\)\\s*\\*\\s*(\\d+(?:\\.\\d+)?)\\s*\$',
    ).firstMatch(t);
    if (coefPost != null) {
      return '$head($outer) = \\frac{$rhs}{${coefPost.group(1)!}}';
    }

    // h(outer) + c
    final plus = RegExp(
      '^$escH\\s*\\(\\s*$escO\\s*\\)\\s*\\+\\s*(.+)\$',
      caseSensitive: false,
    ).firstMatch(t);
    if (plus != null) {
      final c = plus.group(1)!.trim();
      return '$head($outer) = $rhs - $c';
    }

    // h(outer) - c
    final minus = RegExp(
      '^$escH\\s*\\(\\s*$escO\\s*\\)\\s*-\\s*(.+)\$',
      caseSensitive: false,
    ).firstMatch(t);
    if (minus != null) {
      final c = minus.group(1)!.trim();
      return '$head($outer) = $rhs + $c';
    }

    // (h(outer) ± c)^n — take root then undo offset
    final innerPow = RegExp(
      r'^\(\s*' +
          escH +
          r'\s*\(\s*' +
          escO +
          r'\s*\)\s*([+-])\s*([^)]+)\)\s*(?:\^\{?\s*(\d+)\s*\}?|\^(\d)|([²³⁴⁵⁶]))\s*$',
      caseSensitive: false,
    ).firstMatch(t);
    if (innerPow != null) {
      final sign = innerPow.group(1)!;
      final c = innerPow.group(2)!.trim();
      final n = int.tryParse(innerPow.group(3) ?? '') ??
          int.tryParse(innerPow.group(4) ?? '') ??
          _unicodePowerToInt(innerPow.group(5));
      final root = n == 2
          ? '\\sqrt{$rhs}'
          : (n == 3
              ? '\\sqrt[3]{$rhs}'
              : (n != null && n > 1 ? '\\sqrt[$n]{$rhs}' : rhs));
      if (sign == '+') {
        return '$head($outer) = $root - $c';
      }
      return '$head($outer) = $root + $c';
    }

    // Any other compound: if not plain, express solution as h(outer) = rhs
    if (!isPlainFunctionLhs(userLhs) && userCompact.isNotEmpty) {
      return '$head($outer) = $rhs';
    }

    return null;
  }

  /// True when the user's equation already names `J` (do not strip in post-process).
  static bool userEquationUsesJ(EquationInput input) {
    final blob = _userEquationSymbolBlob(input);
    return RegExp(r'(?<![A-Za-z])J(?![a-z])', caseSensitive: false)
        .hasMatch(blob);
  }

  static String _userEquationSymbolBlob(EquationInput input) {
    return [
      input.unknownLhs,
      input.fx,
      input.kernel,
      input.activeYTerm,
      input.effectiveLower,
      input.effectiveUpper,
    ].join(' ');
  }

  /// Prompt block: only symbols from the user's problem.
  static String allowedSymbolsPromptBlock(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final y = input.activeYTerm;
    final eqLhs = input.unknownLhs;
    final solLhs = input.iterateLhs;
    final lhsNote = input.isFirstKind && !input.lhsIsPlain
        ? 'Equation LHS: $eqLhs; solution unknown: $solLhs'
        : 'Unknown LHS (keep exactly): $eqLhs';
    final jNote = userEquationUsesJ(input)
        ? 'You may use J only as already written in the user equation.\n'
        : 'Do NOT introduce J, Jo, J₀, J₁, λ, or any symbol not in the equation.\n';
    return '''
SYMBOL CONTRACT (critical):
• $lhsNote
• VIM iterates: ${h}_0($outer) … ${h}_N($outer); final answer ${h}($outer) = …
• NEVER use $outer as the iterate letter — iterates are ${h}_k($outer), not ${outer}_k($inner)
• Inside every ∫: $y with integration variable $inner only (never ${h}($outer) in the integrand)
• Use f, kernel K, and limits exactly as given — no renaming
• Section tags ##SECTION:y0,y1,… are indices only — all math lines use $h, not y or $outer
$jNote''';
  }

  /// Picard/VIM for (${h}(x))² = f + ∫ K h(t) dt — evaluate ∫ inline, no extra symbols.
  static String squaredLhsVimInstructions({
    required String h,
    required String outer,
    required String inner,
    required String lo,
    required String hi,
    required String kernel,
    required String f,
    required String y,
  }) {
    return '''
WRONG: ${h}_{n+1}($outer) = $f + ∫ K ${h}_n  (linear VIM — only when LHS is $h($outer))
WRONG: introducing J, Jo, J₀, J₁, or any symbol not in the user equation
WRONG: ${h}_k($outer) = \\sqrt{$f} + \\frac{4}{15}$outer^{5/2}  (correction must be inside one \\sqrt)
WRONG: substituting ${h}_{k-1}($inner)=\\sqrt{$inner}+\\frac{4}{15}$inner^{5/2} in step k≥2 (use binomial approx below)
WRONG: nested unevaluated ∫ inside ${h}_k or the final answer

CORRECT workflow (each ##SECTION:yk, k≥1):
1. Set up \\int_{$lo}^{$hi} $kernel\\,d$inner with ${h}_{k-1}($inner) substituted.
   • k=1: use ${h}_0($inner)=\\sqrt{$f}.
   • k≥2: use BINOMIAL APPROX of ${h}_{k-1} from the prior section (e.g. \\sqrt{$inner}+\\frac{2}{15}$inner^{2}+\\cdots).
2. Evaluate that integral completely (split ∫ if needed; only powers of $outer).
3. (${h}_k($outer))^2 = $f + <evaluated integral>  (numeric/LaTeX — not a new letter).
4. ${h}_k($outer) = \\sqrt{$f + <evaluated integral>}  (plus inside \\sqrt).
5. ${h}_k($outer) \\approx \\sqrt{$f} + low-order binomial terms (for the next section only).

Inside ∫ use $y with argument $inner only.''';
  }

  /// Model invented `J_k` when the user equation does not use J.
  static bool solutionHasInventedJSymbols(
    List<String> steps, {
    required EquationInput input,
  }) {
    if (EquationParser.userEquationUsesJ(input)) return false;
    final all = steps.join('\n');
    return RegExp(
      r'(?<![A-Za-z])J_\{?\d|(?<![A-Za-z])J\s*o\s*\(|(?<![A-Za-z])J\d+\s*\(',
      caseSensitive: false,
    ).hasMatch(all);
  }

  /// Placeholders, raw fractions, wrong ∫ form, or incomplete compound-integrand work.
  static bool solutionHasCompoundIntegrandDefects(
    List<String> steps, {
    EquationInput? input,
  }) {
    if (steps.isEmpty) return true;
    final all = steps.join('\n');

    if (RegExp(r'\(\s*\d+\s*\)\s*/\s*\(\s*\d+\s*\)').hasMatch(all)) {
      return true;
    }
    if (RegExp(
      r'·s|illustrative|Continue for|actual values require|Coefficients are|'
      r'\\text\{(?:Repeat|All coefficients)|_\{?k\}?=\d',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }
    if (RegExp(
      r'\\int[^\\n]*y_\{?\d+\}?\([^)]*\)\s*d\s*y\b',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }
    if (RegExp(
      r'\\int[^\\n]*y_\{?\d+\}?\(\s*x\s*\)[^\\n]*d\s*x\b',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }

    String? ans;
    for (final line in steps) {
      if (line.trim().toLowerCase() == '##section:ans') {
        ans = '';
        continue;
      }
      if (ans != null && line.trim().toLowerCase().startsWith('##section:')) {
        break;
      }
      if (ans != null) ans = '$ans\n$line';
    }
    final ansText = ans?.trim() ?? '';
    if (ansText.isEmpty) return true;
    if (RegExp(r'\\int|∫').hasMatch(ansText)) return true;
    if (RegExp(r'·s|illustrative|\.{3}', caseSensitive: false).hasMatch(ansText)) {
      return true;
    }
    return false;
  }

  /// Defects in one ##SECTION block (for phased retry).
  static bool sectionHasCompoundIntegrandDefects(
    String snippet,
    EquationInput input,
  ) {
    if (snippet.trim().isEmpty) return true;
    if (solutionHasCompoundIntegrandDefects(
      snippet.split('\n'),
      input: input,
    )) {
      return true;
    }
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final wrongSub = RegExp(
      RegExp.escape(h) +
          r'_\{?\d+\}?\(' +
          RegExp.escape(outer) +
          r'\)\s*=\s*' +
          RegExp.escape(inner),
      caseSensitive: false,
    );
    for (final line in snippet.split('\n')) {
      final t = line.trim();
      if (wrongSub.hasMatch(t) && !t.contains(r'\int') && !t.contains('∫')) {
        return true;
      }
    }
    return false;
  }

  /// Heuristic: bad squared-LHS solve (wrong sqrt split, ∫ in ans, nested ∫).
  static bool solutionHasSquaredLhsDefects(List<String> steps) {
    if (steps.isEmpty) return true;
    final all = steps.join('\n');

    // u_k(x) = sqrt(x) + term — wrong; must be sqrt(x + term).
    if (RegExp(
      r'[A-Za-z](?:_\{?\d+\}?)?\([^)]+\)\s*=\s*\\sqrt\{\s*[a-zA-Z]\s*\}\s*\+',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }
    if (RegExp(
      r'[A-Za-z](?:_\{?\d+\}?)?\([^)]+\)\s*=\s*√\s*[a-zA-Z]+\s*\+',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }

    String? ans;
    for (final line in steps) {
      if (line.trim().toLowerCase() == '##section:ans') {
        ans = '';
        continue;
      }
      if (ans != null && line.trim().toLowerCase().startsWith('##section:')) {
        break;
      }
      if (ans != null) ans = '$ans\n$line';
    }
    final ansText = ans?.trim() ?? '';
    if (ansText.isEmpty) return true;
    if (RegExp(r'√\s*=\s*|\\sqrt\{\s*=').hasMatch(ansText)) return true;
    if (RegExp(r'=\s*=\s*').hasMatch(ansText)) return true;
    if (RegExp(r'\\int|∫|int_\d').hasMatch(ansText)) return true;
    if (RegExp(r'\(t-\)\s*|\\sqrt\s*\{\s*\\int').hasMatch(ansText)) {
      return true;
    }
    if (RegExp(
      r'[A-Za-z]_\{?\d+\}?\([^)]*\)\s*=\s*[^\\n]*\\sqrt\{[^}]*\\int',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }
    if (RegExp(
      r'[A-Za-z]_\{?\d+\}?\([^)]*\)\s*=\s*\\sqrt\{[^}]*\+\s*\\int',
      caseSensitive: false,
    ).hasMatch(all)) {
      return true;
    }
    return false;
  }

  /// Residual VIM for ∫ K·y = f (first kind).
  static String firstKindVimMethodology(EquationInput input) {
    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final lo = input.effectiveLower;
    final hi = input.effectiveUpper;
    final f = input.effectiveFx;
    final g = input.integralIntegrandExpression;
    final gSub = input.integrandWithIterate(h, 'j');
    final y = input.activeYTerm;
    return '''
═══════════════════════════════════════════════════════
MANDATORY METHOD — FIRST KIND VIM (residual correction)
═══════════════════════════════════════════════════════
Equation: ∫_{$lo}^{$hi} $g d$inner = $f

NEVER use second-kind formula ${h}_{n+1}($outer) = $f + ∫…
NEVER set ${h}_0($outer) = $f

• ${h}_0($outer) = 0 (or a small guess — NOT $f)
• R_j($outer) = ∫_{$lo}^{$hi} $gSub d$inner − ($f)
• ${h}_{j+1}($outer) = ${h}_j($outer) − R_j($outer)
• Inside ∫ use ${h}_j($inner) only (argument $inner, not $outer)
• Evaluate every ∫ completely; use \\frac{p}{q} for fractions
• ##SECTION:ans: final $y with outer variable $outer — fully simplified
═══════════════════════════════════════════════════════''';
  }

  /// Exact VIM/Picard instructions for the equation shape (appended to solver prompts).
  static String vimMethodologyFor(EquationInput input) {
    if (input.isFirstKind) {
      return firstKindVimMethodology(input);
    }
    if (!input.isSecondKind) return '';

    if (input.lhsIsPlain && input.hasCompoundIntegrand) {
      return compoundIntegrandVimMethodology(input);
    }

    if (input.lhsIsPlain) return '';

    final h = input.iterateSymbol;
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    final lo = input.effectiveLower;
    final hi = input.effectiveUpper;
    final lhs = input.unknownLhs;
    final f = input.fx.trim();
    final k = input.kernel.trim();
    final y = input.activeYTerm;
    final d = input.effectiveDifferential;

    if (isSquaredFunctionLhs(lhs)) {
      return '''
═══════════════════════════════════════════════════════
MANDATORY METHOD — SQUARED LHS (e.g. ($h($outer))²)
═══════════════════════════════════════════════════════
Equation: $lhs = $f + ∫_{$lo}^{$hi} $k · $y $d

${squaredLhsVimInstructions(
        h: h,
        outer: outer,
        inner: inner,
        lo: lo,
        hi: hi,
        kernel: k,
        f: f,
        y: y,
      )}

CANONICAL ((x-t) kernel, $f=$outer, ${h}_0=\\sqrt{$outer}) — follow this structure:
• y1: \\int_{$lo}^{$hi} $k\\sqrt{$inner}\\,d$inner=\\frac{4}{15}$outer^{5/2};
  (${h}_1)^2=$outer+\\frac{4}{15}$outer^{5/2}; ${h}_1=\\sqrt{$outer+\\frac{4}{15}$outer^{5/2}}; ${h}_1\\approx\\sqrt{$outer}+\\frac{2}{15}$outer^{2}
• y2: ${h}_1($inner)\\approx\\sqrt{$inner}+\\frac{2}{15}$inner^{2} ⇒ ∫ evaluates to \\frac{4}{15}$outer^{5/2}+\\frac{1}{90}$outer^{4};
  (${h}_2)^2=$outer+that value; ${h}_2=\\sqrt{$outer+…}; ${h}_2\\approx\\sqrt{$outer}+\\frac{2}{15}$outer^{2}+\\cdots
• y3: same pattern — evaluated ∫ only inside the sqrt; NO new symbols

##SECTION:ans: $h($outer)\\approx\\sqrt{$f}+… (binomial series) OR exact \\sqrt{$f+\\sum corrections}; NO ∫ left.
═══════════════════════════════════════════════════════''';
    }

    return '''
═══════════════════════════════════════════════════════
MANDATORY METHOD — COMPOUND / NONLINEAR LHS
═══════════════════════════════════════════════════════
Equation unknown on the left: $lhs (keep this form during iterations)

• ${h}_n($outer) is auxiliary — used only inside ∫ as $y (argument $inner)
• Each iteration must satisfy $lhs = $f + ∫_{$lo}^{$hi} $k · ${h}_{n-1}($inner) $d (or the correct inverse for your LHS shape)
• ##SECTION:ans (every problem): $h($outer) = … fully simplified — NOT $lhs = …
  (e.g. if LHS is 2$h($outer), answer $h($outer)=…; if ($h($outer))², answer $h($outer)=\\sqrt{…}; if $h($outer)+1, solve for $h($outer))
═══════════════════════════════════════════════════════''';
  }

  /// Outer argument in a user LHS, e.g. `(y(x))^2` → `x`.
  static String? extractLhsArgument(String lhs) {
    final t = lhs.trim();
    if (t.isEmpty) return null;
    if (RegExp(r'^(\\int|∫)').hasMatch(t)) return null;
    final m = RegExp(r'[a-zA-Z][\w^{}]*\(([^)]+)\)').firstMatch(t);
    final arg = m?.group(1)?.trim();
    if (arg == null || arg.isEmpty) return null;
    if (arg.length == 1 && RegExp(r'^[a-zA-Z]$').hasMatch(arg)) return arg;
    return EquationPatterns.integrationLetter.firstMatch(arg)?.group(0);
  }

  /// Guess the outer variable from f(x) text.
  static String outerVarFromFx(String fx, {String fallback = 'x'}) {
    final t = fx.trim();
    if (t.isEmpty) return fallback;
    final m = RegExp(r'[a-zA-Z]\s*\(\s*([a-zA-Z])\s*\)').firstMatch(t);
    if (m != null) return (m.group(1) ?? fallback).toLowerCase();

    final letters = <String>[];
    for (final match in RegExp(r'[a-zA-Z]').allMatches(t)) {
      letters.add(match.group(0)!.toLowerCase());
    }
    if (letters.isEmpty) return fallback;
    if (letters.contains('x')) return 'x';
    return letters.first;
  }
}

class LatexUtils {
  LatexUtils._();

  static String clean(String raw) {
    var s = raw.trim();
    s = s.replaceFirst(EquationPatterns.leadingNumber, '');
    s = s.trim();
    if (s.startsWith(r'\[') && s.endsWith(r'\]')) {
      s = s.substring(2, s.length - 2).trim();
    } else if (s.startsWith(r'$$') && s.endsWith(r'$$')) {
      s = s.substring(2, s.length - 2).trim();
    }
    if (s.startsWith(r'\(') && s.endsWith(r'\)')) {
      s = s.substring(2, s.length - 2).trim();
    } else if (s.startsWith(r'$') && s.endsWith(r'$')) {
      s = s.substring(1, s.length - 1).trim();
    }
    return s;
  }

  static String stripLatexWords(String s) => s
      .replaceAll(EquationPatterns.latexDelimiters, '')
      .replaceAll(EquationPatterns.multipleSpaces, ' ')
      .trim();

  static bool looksLikePlainText(String s) {
    if (s.contains(r'\frac') ||
        s.contains(r'\int') ||
        s.contains(r'\sum') ||
        s.contains(r'\sin') ||
        s.contains(r'\cos') ||
        s.contains(r'\left') ||
        s.contains(r'\right') ||
        s.contains('∫') ||
        s.contains(r'\cdot') ||
        s.contains(r'\lambda') ||
        s.contains(r'\mu') ||
        s.contains(r'\partial')) {
      return false;
    }
    if (s.contains('=') && (s.contains('^') || s.contains('_'))) {
      return false;
    }
    return s.trim().split(EquationPatterns.wordSplit).length >= 2;
  }

  static const _unicodeSub = {
    '₀': '0',
    '₁': '1',
    '₂': '2',
    '₃': '3',
    '₄': '4',
    '₅': '5',
    '₆': '6',
    '₇': '7',
    '₈': '8',
    '₉': '9',
  };

  static const _unicodeSuper = {
    '⁰': '0',
    '¹': '1',
    '²': '2',
    '³': '3',
    '⁴': '4',
    '⁵': '5',
    '⁶': '6',
    '⁷': '7',
    '⁸': '8',
    '⁹': '9',
    'ᵗ': 't',
    'ˣ': 'x',
    'ᵃ': 'a',
    'ᵇ': 'b',
    'ⁿ': 'n',
  };

  static String _mapUnicodeDigits(String run, Map<String, String> table) {
    final b = StringBuffer();
    for (final ch in run.runes) {
      final c = String.fromCharCode(ch);
      b.write(table[c] ?? c);
    }
    return b.toString();
  }

  /// Normalizes free-form user input (Unicode ∫ limits, superscripts, etc.).
  static String normalizeUserEquation(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return s;

    s = s.replaceAll('·', '*').replaceAll('×', '*').replaceAll('⋅', '*');
    s = s.replaceAll('−', '-').replaceAll('–', '-').replaceAll('—', '-');

    // Unicode ∫₀ˣ / ∫₀¹ / ∫₀ᵗ → ∫_0^x etc.
    final intLimit = RegExp(r'∫([₀₁₂₃₄₅₆₇₈₉]+)([⁰¹²³⁴⁵⁶⁷⁸⁹ᵗˣᵃ-ᶻ]*)');
    while (true) {
      final m = intLimit.firstMatch(s);
      if (m == null) break;
      final lo = _mapUnicodeDigits(m.group(1)!, _unicodeSub);
      final hiRaw = m.group(2) ?? '';
      final hi = hiRaw.isEmpty ? '' : _mapUnicodeDigits(hiRaw, _unicodeSuper);
      final rep = hi.isEmpty ? '∫_$lo' : '∫_${lo}^$hi';
      s = s.replaceFirst(m.group(0)!, rep);
    }

    // General unicode superscripts on variables: x³, eˣ, t²
    s = s.replaceAllMapped(RegExp(r'([a-zA-Z])([⁰¹²³⁴⁵⁶⁷⁸⁹]+)'), (m) {
      final sup = _mapUnicodeDigits(m.group(2)!, _unicodeSuper);
      return '${m.group(1)}^$sup';
    });
    s = s.replaceAllMapped(RegExp(r'([a-zA-Z])ˣ'), (m) => '${m.group(1)}^x');
    s = s.replaceAllMapped(RegExp(r'([a-zA-Z])ᵗ'), (m) => '${m.group(1)}^t');

    // eˣ standalone
    s = s.replaceAll('eˣ', 'e^x').replaceAll('e^x', 'e^x');

    final iv = EquationParser.trailingIntegralDifferentialVar(s) ?? 't';
    s = EquationParser.repairSplitIntegrandBrackets(s, innerVar: iv);

    return s;
  }

  /// Student-friendly preview text — Unicode ∫, superscripts, subscripts; no LaTeX.
  static String equationToReadable(String eq) {
    if (eq.trim().isEmpty) return '';
    var s = normalizeUserEquation(eq.trim());
    if (s.contains(r'\')) {
      s = _stripLatexCommandsForDisplay(s);
    }
    return _prettifyStudentMath(s);
  }

  /// Converts a LaTeX-ish hint/snippet to the same student-readable style.
  static String snippetToReadable(String raw) {
    if (raw.trim().isEmpty) return '';
    return equationToReadable(
      raw
          .replaceAll(r'\,', ' ')
          .replaceAll(r'\!', '')
          .replaceAll(r'\quad', ' ')
          .replaceAll(r'\to', '→'),
    );
  }

  static String _prettifyStudentMath(String s) {
    var out = s;

    out = out.replaceAllMapped(
      RegExp(r'∫_([0-9a-zA-Zπ]+)\^([0-9a-zA-Zπ]+)'),
      (m) =>
          '∫${_asciiToUnicodeSub(m.group(1)!)}${_asciiToUnicodeSuper(m.group(2)!)}',
    );
    out = out.replaceAllMapped(
      RegExp(r'∫_([0-9a-zA-Zπ]+)(?!\^)'),
      (m) => '∫${_asciiToUnicodeSub(m.group(1)!)}',
    );

    out = out.replaceAllMapped(
      RegExp(r'sqrt\(([^)]+)\)', caseSensitive: false),
      (m) => '√(${m.group(1)!})',
    );

    out = out.replaceAllMapped(
      RegExp(r'([a-zA-Z])_(\d+)'),
      (m) => '${m.group(1)!}${_asciiToUnicodeSub(m.group(2)!)}',
    );
    out = out.replaceAllMapped(
      RegExp(r'([a-zA-Z])\^(\d+)'),
      (m) => '${m.group(1)!}${_asciiToUnicodeSuper(m.group(2)!)}',
    );
    out = out.replaceAllMapped(
      RegExp(r'([a-zA-Z])\^([a-zA-Z])'),
      (m) => '${m.group(1)!}${_asciiToUnicodeSuper(m.group(2)!)}',
    );

    for (var pass = 0; pass < 8; pass++) {
      final next = out.replaceAllMapped(
        RegExp(r'\((\d+)\)\s*/\s*\((\d+)\)'),
        (m) =>
            _unicodeVulgarFraction(m.group(1)!, m.group(2)!) ??
            '${m.group(1)}/${m.group(2)}',
      );
      if (next == out) break;
      out = next;
    }
    out = out.replaceAllMapped(
      RegExp(r'\b(\d+)\s*/\s*(\d+)\b'),
      (m) => _unicodeVulgarFraction(m.group(1)!, m.group(2)!) ?? m.group(0)!,
    );

    out = out.replaceAll('*', '·');
    out = out.replaceAllMapped(
      RegExp(r'\)\s*d([a-zA-Z])\b'),
      (m) => ') d${m.group(1)!}',
    );
    out = out.replaceAllMapped(
      RegExp(r'\s*([+\-=])\s*'),
      (m) => ' ${m.group(1)!} ',
    );
    out = out.replaceAllMapped(RegExp(r'\s+'), (m) => ' ');
    return out.trim();
  }

  static String? _unicodeVulgarFraction(String n, String d) {
    const map = {
      '1/2': '½',
      '1/3': '⅓',
      '2/3': '⅔',
      '1/4': '¼',
      '3/4': '¾',
      '1/5': '⅕',
      '2/5': '⅖',
      '3/5': '⅗',
      '4/5': '⅘',
      '1/6': '⅙',
      '5/6': '⅚',
      '1/8': '⅛',
      '3/8': '⅜',
      '5/8': '⅝',
      '7/8': '⅞',
    };
    return map['$n/$d'];
  }

  static String _stripLatexCommandsForDisplay(String s) {
    var out = s;
    for (var i = 0; i < 24; i++) {
      final next = out.replaceAllMapped(
        RegExp(r'\\frac\{([^{}]*)\}\{([^{}]*)\}'),
        (m) => '(${m.group(1)!})/(${m.group(2)!})',
      );
      if (next == out) break;
      out = next;
    }
    out = out.replaceAllMapped(
      RegExp(r'\\text\{([^{}]*)\}'),
      (m) => m.group(1)!,
    );
    return out
        .replaceAll(r'\int', '∫')
        .replaceAll(r'\sin', 'sin')
        .replaceAll(r'\cos', 'cos')
        .replaceAll(r'\tan', 'tan')
        .replaceAll(r'\ln', 'ln')
        .replaceAll(r'\sqrt', '√')
        .replaceAll(r'\pi', 'π')
        .replaceAll(r'\cdot', '·')
        .replaceAll(r'\times', '×')
        .replaceAllMapped(RegExp(r'\\[a-zA-Z]+'), (_) => '')
        .replaceAll('{', '')
        .replaceAll('}', '')
        .replaceAll(r'\,', ' ')
        .replaceAll('\\', '');
  }

  static String _asciiToUnicodeSub(String ascii) {
    const map = {
      '0': '₀',
      '1': '₁',
      '2': '₂',
      '3': '₃',
      '4': '₄',
      '5': '₅',
      '6': '₆',
      '7': '₇',
      '8': '₈',
      '9': '₉',
      'π': 'π',
    };
    return ascii.split('').map((c) => map[c] ?? c).join();
  }

  static String _asciiToUnicodeSuper(String ascii) {
    const map = {
      '0': '⁰',
      '1': '¹',
      '2': '²',
      '3': '³',
      '4': '⁴',
      '5': '⁵',
      '6': '⁶',
      '7': '⁷',
      '8': '⁸',
      '9': '⁹',
      'x': 'ˣ',
      't': 'ᵗ',
      'n': 'ⁿ',
      'π': 'π',
    };
    return ascii.split('').map((c) => map[c] ?? c).join();
  }

  static String _latexLimit(String limit) {
    var l = limit.trim();
    if (l.isEmpty) return l;
    l = l.replaceAll('π', r'\pi');
    l = l.replaceAll('τ', r'\tau');
    l = l.replaceAll('ξ', r'\xi');
    l = l.replaceAllMapped(
      RegExp(r'\\(pi|tau|xi)\s*/\s*([^{}\s]+)'),
      (m) => r'\frac{\' + m.group(1)! + '}{' + m.group(2)! + '}',
    );
    return convertSlashesToFrac(l);
  }

  static String equationToLatex(String eq) {
    if (eq.isEmpty) return '';
    var s = normalizeUserEquation(eq.trim());

    // √(…) and sqrt(…)
    for (var pass = 0; pass < 24; pass++) {
      final before = s;
      s = s.replaceAllMapped(
        RegExp(r'√\(([^()]+)\)'),
        (m) => r'\sqrt{' + _latexLimit(m.group(1)!) + r'}',
      );
      s = s.replaceAllMapped(
        RegExp(r'sqrt\(([^()]+)\)'),
        (m) => r'\sqrt{' + _latexLimit(m.group(1)!) + r'}',
      );
      if (s == before) break;
    }

    // ∫ limits with parenthesized upper bound: ∫_0^(π/2)
    s = s.replaceAllMapped(
      RegExp(r'∫_([^\^]+)\^\(([^)]+)\)'),
      (m) =>
          r'\int_{' +
          _latexLimit(m.group(1)!) +
          r'}^{' +
          _latexLimit(m.group(2)!) +
          r'}',
    );
    s = s.replaceAllMapped(
      EquationPatterns.integralSubSup,
      (m) =>
          r'\int_{' +
          _latexLimit(m.group(1)!) +
          r'}^{' +
          _latexLimit(m.group(2)!) +
          r'}',
    );
    s = s.replaceAll('∫', r'\int');

    for (final pair in [
      ('sin', r'\sin'),
      ('cos', r'\cos'),
      ('tan', r'\tan'),
      ('exp', r'\exp'),
      ('ln', r'\ln'),
    ]) {
      s = s.replaceAll(pair.$1, pair.$2);
    }

    s = s
        .replaceAll('π', r'\pi')
        .replaceAll('τ', r'\tau')
        .replaceAll('ξ', r'\xi');
    s = s.replaceAllMapped(
      RegExp(r'\\(pi|tau|xi)\s*/\s*([^{}\s]+)'),
      (m) => r'\frac{\' + m.group(1)! + '}{' + m.group(2)! + '}',
    );

    s = s.replaceAllMapped(
      EquationPatterns.differentialSpacing,
      (m) => r' \, d' + m.group(1)!,
    );
    s = s.replaceAllMapped(
      EquationPatterns.bareExponent,
      (m) => '^{${m.group(1)!}}',
    );
    s = s.replaceAllMapped(
      RegExp(r'(\d+)/\\sqrt\{([^}]+)\}'),
      (m) => r'\frac{' + m.group(1)! + r'}{\sqrt{' + m.group(2)! + r'}}',
    );
    s = convertSlashesToFrac(s);
    return s;
  }

  /// Turns slash notation (`a/b`, `dy(t)/dt`, `(a+b)/c`) into `\frac{}{}` for math preview.
  static String convertSlashesToFrac(String input) {
    if (input.isEmpty) return input;
    var s = input;
    for (var i = 0; i < 32; i++) {
      // (?<!\^) guard: `x^(6)/(60)` means (x^6)/60, never x^(6/60) — this
      // app never asks the model for genuine fractional exponents (roots
      // are always written with √), so a paren-fraction immediately after
      // `^` is always the "power, then separately divide" pattern, not a
      // fractional power. Without this guard the two are indistinguishable
      // text-wise and the wrong one (silently incorrect math) wins.
      final next = s.replaceAllMapped(
        RegExp(r'(?<!\^)\(\s*(\d+)\s*\)\s*/\s*\(\s*(\d+)\s*\)'),
        (m) => r'\frac{' + m.group(1)! + '}{' + m.group(2)! + '}',
      );
      if (next == s) break;
      s = next;
    }
    for (var pass = 0; pass < 48; pass++) {
      // Find the rightmost top-level division slash. When the left operand
      // is immediately preceded by `^` (e.g. `x^{6}/60`), that's NOT the
      // ambiguous "fractional exponent" case the (?<!\^) guard above
      // protects against — `x^(N)` has already been braced to `x^{N}` by
      // this point in the pipeline, so `x^{6}/60` unambiguously means
      // `(x^6)/60`, never `x^(6/60)`. Pull the whole `base^{exp}` in as the
      // numerator instead of refusing to convert: x^6/60 is the single most
      // common shape this app produces (a VIM coefficient), so refusing to
      // fracify it left nearly every coefficient line rendering as flat
      // inline text — math.tex happily renders `x^{6}/60` as valid (but
      // unstacked) TeX, so this never threw and never hit the fallback path
      // that would have surfaced the problem.
      var searchEnd = s.length;
      var slash = -1;
      var num = '';
      var den = '';
      while (true) {
        final candidate = _indexOfDivisionSlash(s, before: searchEnd);
        if (candidate < 0) break;
        final candNum = _operandLeftOfSlash(s, candidate);
        final candDen = _operandRightOfSlash(s, candidate + 1);
        if (candNum.isEmpty || candDen.isEmpty) break;
        final numStart = candidate - candNum.length;
        if (numStart > 0 && s[numStart - 1] == '^') {
          final baseStart = _startOfExponentBase(s, numStart - 1);
          slash = candidate;
          num = s.substring(baseStart, candidate);
          den = candDen;
          break;
        }
        slash = candidate;
        num = candNum;
        den = candDen;
        break;
      }
      if (slash < 0) break;
      s = s.substring(0, slash - num.length) +
          r'\frac{' +
          num +
          '}{' +
          den +
          '}' +
          s.substring(slash + 1 + den.length);
    }
    return s;
  }

  /// Scans backward from `^` at [caretIndex] to find where its base token
  /// starts — a bare identifier run (`x`, `t`) or a parenthesized group
  /// (`(x-t)`), so `base^{exp}` can be pulled in whole as a fraction
  /// numerator instead of leaving the base outside `\frac{}{}`.
  static int _startOfExponentBase(String s, int caretIndex) {
    if (caretIndex <= 0) return caretIndex;
    if (s[caretIndex - 1] == ')') {
      var depth = 1;
      var j = caretIndex - 2;
      while (j >= 0 && depth > 0) {
        if (s[j] == ')') depth++;
        if (s[j] == '(') depth--;
        j--;
      }
      return j + 1;
    }
    var j = caretIndex - 1;
    while (j >= 0 && RegExp(r'[0-9a-zA-Z_]').hasMatch(s[j])) {
      j--;
    }
    return j + 1;
  }

  static int _indexOfDivisionSlash(String s, {int? before}) {
    var depthParen = 0;
    var depthBrace = 0;
    for (var i = (before ?? s.length) - 1; i >= 0; i--) {
      final c = s[i];
      if (c == ')') depthParen++;
      if (c == '(') depthParen--;
      if (c == '}') depthBrace++;
      if (c == '{') depthBrace--;
      if (c == '/' && depthParen == 0 && depthBrace == 0) {
        if (i > 0 && s[i - 1] == '\\') continue;
        return i;
      }
    }
    return -1;
  }

  static String _operandLeftOfSlash(String s, int slash) {
    var end = slash;
    while (end > 0 && s[end - 1] == ' ') {
      end--;
    }
    if (end <= 0) return '';

    var i = end - 1;
    if (s[i] == ')') {
      var depth = 1;
      i--;
      while (i >= 0 && depth > 0) {
        if (s[i] == ')') depth++;
        if (s[i] == '(') depth--;
        i--;
      }
      var start = i + 1;
      while (start > 0 && RegExp(r'[a-zA-Z]').hasMatch(s[start - 1])) {
        start--;
      }
      return s.substring(start, end);
    }

    if (s[i] == '}') {
      var depth = 1;
      i--;
      while (i >= 0 && depth > 0) {
        if (s[i] == '}') depth++;
        if (s[i] == '{') depth--;
        i--;
      }
      return s.substring(i + 1, end);
    }

    final tokenEnd = end;
    while (i >= 0 && RegExp(r'[0-9a-zA-Z._^+\-*)]').hasMatch(s[i])) {
      i--;
    }
    return s.substring(i + 1, tokenEnd);
  }

  static String _operandRightOfSlash(String s, int start) {
    var i = start;
    while (i < s.length && s[i] == ' ') {
      i++;
    }
    if (i >= s.length) return '';

    if (s[i] == '(') {
      var depth = 1;
      var j = i + 1;
      while (j < s.length && depth > 0) {
        if (s[j] == '(') depth++;
        if (s[j] == ')') depth--;
        j++;
      }
      return s.substring(i, j);
    }

    if (s[i] == '{') {
      final end = _endOfBracedGroup(s, i);
      return s.substring(i, end);
    }

    if (s[i] == r'\' && s.startsWith(r'\frac{', i)) {
      return s.substring(i, _endOfLatexFrac(s, i));
    }

    final b = i;
    while (i < s.length && RegExp(r'[0-9a-zA-Z._^+\-*)]').hasMatch(s[i])) {
      i++;
    }
    return s.substring(b, i);
  }

  static int _endOfBracedGroup(String s, int openBrace) {
    if (openBrace >= s.length || s[openBrace] != '{') return openBrace;
    var depth = 0;
    var j = openBrace;
    while (j < s.length) {
      if (s[j] == '{') depth++;
      if (s[j] == '}') {
        depth--;
        if (depth == 0) return j + 1;
      }
      j++;
    }
    return s.length;
  }

  static int _endOfLatexFrac(String s, int backslashIndex) {
    var i = backslashIndex;
    if (!s.startsWith(r'\frac{', i)) return i;
    i = _endOfBracedGroup(s, i + 5);
    if (i < s.length && s[i] == '{') {
      i = _endOfBracedGroup(s, i);
    }
    return i;
  }

  static String toPlain(String latex) => latex
      .replaceAll(r'\frac{', '(')
      .replaceAll(r'}{', ')/(')
      .replaceAll(r'}', ')')
      .replaceAll(r'\int_{', '∫_')
      .replaceAll(r'^{', '^')
      .replaceAll(r'\cdot', '*')
      .replaceAll(r'\sin', 'sin')
      .replaceAll(r'\cos', 'cos')
      .replaceAll(r'\exp', 'exp')
      .replaceAll(r'\ln', 'ln')
      .replaceAll(r'\left', '')
      .replaceAll(r'\right', '')
      .replaceAll(r'\(', '')
      .replaceAll(r'\)', '')
      .replaceAll(r'\,', ' ')
      .replaceAll(r'\\', '');

  static String fixExplanationSpacing(String s) => s.replaceAllMapped(
        EquationPatterns.camelCaseGap,
        (m) => '${m.group(1)} ${m.group(2)}',
      );
}
