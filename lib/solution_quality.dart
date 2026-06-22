import 'equation_utils.dart';
import 'solution_parser.dart' show iterateResultLine, highestDeliveredIterateIndex, sectionSnippet;

/// Local checks on a single phased ##SECTION during solving (no extra API verify pass).
class SolutionQuality {
  SolutionQuality._();

  /// Decimal coefficients (e.g. 4.666667) — VIM steps must use exact fractions.
  static bool hasDecimalApproximations(String text) {
    if (text.trim().isEmpty) return false;
    if (RegExp(r'\d+\.\d{2,}').hasMatch(text)) return true;
    if (RegExp(r'=\s*-?\d+\.\d+').hasMatch(text)) return true;
    return false;
  }

  /// First-kind solve used second-kind Picard formula.
  static bool usesSecondKindFormulaInFirstKind(
    List<String> steps,
    EquationInput input,
  ) {
    if (!input.isFirstKind) return false;
    final h = RegExp.escape(input.iterateSymbol);
    final outer = RegExp.escape(input.outerVariable);
    final all = steps.join('\n');
    return RegExp(
      h + r'_\{?\d+\}?\(' + outer + r'\)\s*=\s*[^\\n]*\+\s*(?:\\int|∫)',
      caseSensitive: false,
    ).hasMatch(all);
  }

  /// Second-kind solve used first-kind residual subtraction.
  static bool usesFirstKindFormulaInSecondKind(
    List<String> steps,
    EquationInput input,
  ) {
    if (input.isFirstKind) return false;
    final h = RegExp.escape(input.iterateSymbol);
    final outer = RegExp.escape(input.outerVariable);
    final all = steps.join('\n');
    return RegExp(
      h +
          r'_\{?\d+\}?\(' +
          outer +
          r'\)\s*=\s*' +
          h +
          r'_\{?\d+\}?\(' +
          outer +
          r'\)\s*-',
      caseSensitive: false,
    ).hasMatch(all);
  }

  /// Aggregate local defects for a full solution.
  static ({bool shouldRetry, String reason}) evaluate(
    List<String> steps, {
    required EquationInput input,
  }) {
    if (steps.isEmpty) {
      return (shouldRetry: true, reason: 'Empty solution');
    }

    final all = steps.join('\n');

    if (hasDecimalApproximations(all)) {
      return (
        shouldRetry: true,
        reason: 'Decimal approximations found — use exact \\\\frac{p}{q} fractions only',
      );
    }

    if (input.isFirstKind && usesSecondKindFormulaInFirstKind(steps, input)) {
      return (
        shouldRetry: true,
        reason: 'First kind must use residual VIM: y_{j+1}=y_j−(∫G·y_j−f), never y=f+∫',
      );
    }

    if (!input.isFirstKind && usesFirstKindFormulaInSecondKind(steps, input)) {
      return (
        shouldRetry: true,
        reason: 'Second kind must use Picard VIM: y_{j+1}=f±∫G·y_j, never y_{j+1}=y_j−R',
      );
    }

    if (input.lhsIsSquaredOnFunction &&
        EquationParser.solutionHasSquaredLhsDefects(steps)) {
      return (
        shouldRetry: true,
        reason: 'Squared LHS: √(f+correction) must be one sqrt; no ∫ in final answer',
      );
    }

    if (EquationParser.solutionHasInventedJSymbols(steps, input: input)) {
      return (
        shouldRetry: true,
        reason: 'Do not invent J symbols — use only symbols from the equation',
      );
    }

    if (input.hasCompoundIntegrand &&
        EquationParser.solutionHasCompoundIntegrandDefects(steps, input: input)) {
      return (
        shouldRetry: true,
        reason: 'Compound ∫: keep full kernel·bracket G; substitute inside bracket only',
      );
    }

    final ans = sectionSnippet(steps, 'ans');
    if (ans == null || ans.trim().isEmpty) {
      return (shouldRetry: true, reason: 'Missing or empty ##SECTION:ans');
    }

    if (RegExp(r'\\int|∫').hasMatch(ans) &&
        !input.lhsIsSquaredOnFunction) {
      return (
        shouldRetry: true,
        reason: 'Final answer must not contain unevaluated integrals',
      );
    }

    if (ansInconsistentWithLastIterate(steps, input)) {
      return (
        shouldRetry: true,
        reason: 'Final answer must match the last VIM iterate ${input.iterateSymbol}_${input.effectiveIterations}',
      );
    }

    return (shouldRetry: false, reason: '');
  }

  /// True when ##SECTION:ans RHS differs from y_N result (first/plain second kind).
  static bool ansInconsistentWithLastIterate(
    List<String> steps,
    EquationInput input,
  ) {
    if (input.lhsIsSquaredOnFunction) return false;
    final n = highestDeliveredIterateIndex(steps);
    if (n < 1) return false;
    final last = iterateResultLine(steps, 'y$n', input);
    if (last == null) return false;

    final ans = sectionSnippet(steps, 'ans');
    if (ans == null) return false;

    final h = RegExp.escape(input.iterateSymbol);
    final outer = RegExp.escape(input.outerVariable);
    final lastRhs = RegExp(
      h + r'_\{?\d+\}?\(' + outer + r'\)\s*=\s*(.+)',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(last)?.group(1)?.trim().split('\n').first.trim();
    if (lastRhs == null || lastRhs.isEmpty) return false;

    final ansLines = ans
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('##'))
        .toList();
    if (ansLines.isEmpty) return false;

    final ansLine = ansLines.last;
    if (RegExp(r'\\int|∫').hasMatch(ansLine)) return true;

    final normalizedLast = _normalizeExpr(lastRhs);
    final normalizedAns = _normalizeExpr(
      RegExp(r'=\s*(.+)$').firstMatch(ansLine)?.group(1)?.trim() ?? ansLine,
    );
    if (normalizedAns.isEmpty) return false;
    return normalizedLast != normalizedAns;
  }

  static String _normalizeExpr(String s) {
    return s
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('−', '-')
        .replaceAll('×', '*')
        .toLowerCase();
  }

  /// Sections that need re-solving after a full pass (newest first).
  static List<String> defectiveSections(List<String> steps, EquationInput input) {
    final n = input.effectiveIterations;
    final bad = <String>[];

    void check(String key) {
      final sn = sectionSnippet(steps, key);
      if (sn == null || sn.trim().isEmpty) {
        bad.add(key);
        return;
      }
      if (sectionIssues(sn, input, sectionKey: key).isNotEmpty) {
        bad.add(key);
      }
    }

    check('y0');
    for (var k = 1; k <= n; k++) {
      check('y$k');
    }
    check('ans');

    if (ansInconsistentWithLastIterate(steps, input)) {
      bad.add('ans');
    }

    if (input.isFirstKind && usesSecondKindFormulaInFirstKind(steps, input)) {
      for (var k = 1; k <= n; k++) {
        bad.add('y$k');
      }
    }

    if (input.lhsIsSquaredOnFunction &&
        EquationParser.solutionHasSquaredLhsDefects(steps)) {
      bad.add('ans');
      if (n >= 1) bad.add('y$n');
    }

    if (input.hasCompoundIntegrand &&
        EquationParser.solutionHasCompoundIntegrandDefects(steps, input: input)) {
      for (var k = 1; k <= n; k++) {
        bad.add('y$k');
      }
      bad.add('ans');
    }

    // y0 first if needed, then y1…yN, then ans (each step builds on prior).
    final seen = <String>{};
    final order = <String>[];
    void addUnique(String key) {
      if (seen.add(key)) order.add(key);
    }

    if (bad.contains('y0')) addUnique('y0');
    for (var k = 1; k <= n; k++) {
      if (bad.contains('y$k')) addUnique('y$k');
    }
    if (bad.contains('ans')) addUnique('ans');

    // Broken iterate poisons all later steps — recompute downstream in order.
    for (var k = 1; k <= n; k++) {
      if (!bad.contains('y$k')) continue;
      for (var j = k + 1; j <= n; j++) {
        addUnique('y$j');
      }
      addUnique('ans');
    }

    return order;
  }

  /// Defects in one phased ##SECTION block.
  static List<String> sectionIssues(
    String snippet,
    EquationInput input, {
    String? sectionKey,
  }) {
    final issues = <String>[];
    if (snippet.trim().isEmpty) {
      issues.add('Section is empty');
      return issues;
    }
    if (hasDecimalApproximations(snippet)) {
      issues.add('Use exact fractions like (2/3)x² — no decimals');
    }
    if (input.hasCompoundIntegrand &&
        EquationParser.sectionHasCompoundIntegrandDefects(snippet, input)) {
      issues.add('Keep full integrand G=${input.integralIntegrandExpression}');
    }
    if (input.isFirstKind &&
        RegExp(
          RegExp.escape(input.iterateSymbol) +
              r'_\{?\d+\}?\(' +
              RegExp.escape(input.outerVariable) +
              r'\)\s*=\s*[^\\n]*\+\s*(?:\\int|∫)',
          caseSensitive: false,
        ).hasMatch(snippet)) {
      issues.add('First kind: use residual subtraction, not f+∫');
    }
    if (sectionKey != null &&
        sectionKey.startsWith('y') &&
        sectionKey != 'y0' &&
        _iterateRhsIsInnerVariable(snippet, input)) {
      issues.add(
        'Result must be ${input.iterateSymbol}_k(${input.outerVariable}) = expression in '
        '${input.outerVariable} — never = ${input.integrationArgument} alone',
      );
    }
    if (sectionKey != null &&
        sectionKey.startsWith('y') &&
        sectionKey != 'y0' &&
        _iterateMissingOuterOnRhs(snippet, input, sectionKey: sectionKey)) {
      issues.add(
        'Result line must be simplified in ${input.outerVariable} only (e.g. ${input.outerVariable}, '
        '${input.outerVariable}²) — check arithmetic and copy prior iterate exactly',
      );
    }
    if (!input.isFirstKind &&
        usesFirstKindFormulaInSecondKind(snippet.split('\n'), input)) {
      issues.add('Second kind: use f±∫ Picard formula, not y_k=y_{k-1}−R');
    }
    if (!input.isFirstKind &&
        input.effectiveIntegralSign == '-' &&
        _snippetUsesPlusIntegral(snippet)) {
      issues.add(
        'Equation has MINUS before ∫ — use ${input.effectiveFx} − ∫… not + ∫',
      );
    }
    if (snippetLeavesIntegralUnevaluated(snippet, sectionKey: sectionKey)) {
      issues.add('Evaluate every ∫ completely — result must be powers of ${input.outerVariable} only');
    }
    if (sectionKey == 'ans') {
      if (RegExp(r'\\int|∫').hasMatch(snippet)) {
        issues.add('Final answer must not contain unevaluated integrals');
      }
      if (RegExp(r'\.{3}|illustrative|Continue for', caseSensitive: false)
          .hasMatch(snippet)) {
        issues.add('Final answer must be fully simplified — no placeholders');
      }
    }
    if (EquationParser.solutionHasInventedJSymbols(
      snippet.split('\n'),
      input: input,
    )) {
      issues.add('Do not invent J symbols — use ${input.iterateSymbol} only');
    }
    return issues;
  }

  static bool _snippetUsesPlusIntegral(String snippet) {
    return RegExp(r'=\s*[^\\n]*\+\s*(?:\\int|∫)').hasMatch(snippet) &&
        !RegExp(r'=\s*[^\\n]*-\s*(?:\\int|∫)').hasMatch(snippet);
  }

  static bool _iterateRhsIsInnerVariable(String snippet, EquationInput input) {
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    if (outer == inner) return false;
    final h = RegExp.escape(input.iterateSymbol);
    return RegExp(
      h +
          r'_\{?\d+\}?\(' +
          RegExp.escape(outer) +
          r'\)\s*=\s*' +
          RegExp.escape(inner) +
          r'\s*$',
      caseSensitive: false,
    ).hasMatch(snippet);
  }

  static bool _iterateMissingOuterOnRhs(
    String snippet,
    EquationInput input, {
    required String sectionKey,
  }) {
    final outer = input.outerVariable;
    final inner = input.integrationArgument;
    if (outer == inner) return false;

    final idx = RegExp(r'^y(\d+)$').firstMatch(sectionKey)?.group(1);
    if (idx == null || idx == '0') return false;

    final h = RegExp.escape(input.iterateSymbol);
    final m = RegExp(
      h +
          r'_\{?' +
          idx +
          r'\}?\(' +
          RegExp.escape(outer) +
          r'\)\s*=\s*(.+)',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(snippet);
    if (m == null) return false;

    final rhs = m.group(1)!.trim().split('\n').first.trim();
    if (RegExp(r'^0$').hasMatch(rhs)) return false;
    return !RegExp(RegExp.escape(outer) + r'(?![a-zA-Z0-9_])').hasMatch(rhs);
  }

  /// True when an iterate/answer line still contains an unevaluated ∫.
  static bool snippetLeavesIntegralUnevaluated(
    String snippet, {
    String? sectionKey,
  }) {
    if (sectionKey == 'y0') return false;
    final lines = snippet.split('\n');
    for (var i = lines.length - 1; i >= 0; i--) {
      final t = lines[i].trim();
      if (t.isEmpty || t.startsWith('##')) continue;
      if (!RegExp(r'\\int|∫').hasMatch(t)) continue;
      if (RegExp(r'##LABEL:\s*Set up', caseSensitive: false).hasMatch(t)) {
        continue;
      }
      // Setup lines are OK; result lines with ∫ are not.
      if (RegExp(r'_\{?\d+\}?\([^)]+\)\s*=').hasMatch(t) ||
          sectionKey == 'ans') {
        return true;
      }
      if (i > 0 &&
          lines[i - 1].toLowerCase().contains('##label:integrate')) {
        return true;
      }
    }
    return false;
  }
}
