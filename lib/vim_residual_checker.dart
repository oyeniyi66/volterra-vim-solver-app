import 'equation_utils.dart';
import 'math_eval.dart';
import 'solution_parser.dart' show iterateResultLine, highestDeliveredIterateIndex;

/// Result of plugging a candidate VIM solution back into the original
/// equation and checking, numerically, whether it actually balances.
class ResidualCheckResult {
  final bool hasIssue;
  final String feedback;
  const ResidualCheckResult({required this.hasIssue, this.feedback = ''});
  static const ok = ResidualCheckResult(hasIssue: false);
}

/// Numeric ground-truth check for VIM solver output.
///
/// Every other check in this app (SolutionQuality) is a regex lint — it only
/// catches known *formatting* anti-patterns (decimals, wrong formula shape,
/// leftover ∫). None of those checks verify the integration/algebra is
/// actually correct, so a wrong-but-well-formatted answer passes every gate.
///
/// This checker plugs real numbers into the model's own f(x), kernel, and
/// iterate expressions and tests the VIM recursion directly:
///   second kind: y_k(x) should equal f(x) ± ∫ K(x,t)·G(y_{k-1}(t)) dt
///   first kind:  y_k(x) should equal y_{k-1}(x) − (∫ G(y_{k-1}) dt − f(x))
/// at a few sample x values, using numeric integration (Simpson's rule) — no
/// symbolic integration required. It deliberately checks each iterate
/// against the model's *own* previous iterate (not a hand-derived ground
/// truth), so it catches "did you correctly integrate/simplify going from
/// y_{k-1} to y_k" even when earlier iterates also had issues.
///
/// Not supported (skipped, never flagged): squared LHS and other non-plain
/// LHS shapes, where the recursion itself is nonlinear/ambiguous to check
/// this way. Anything that fails to parse/evaluate (unsupported syntax,
/// domain errors) is silently skipped rather than flagged, to avoid false
/// positives blocking a correct answer.
class VimResidualChecker {
  VimResidualChecker._();

  static const _samplePoints = [0.3, 0.6, 0.9];
  static const _relTol = 5e-3;
  static const _derivStep = 1e-4;
  static const _simpsonIntervals = 64;

  static ResidualCheckResult check(List<String> steps, EquationInput input) {
    // input.lhsIsPlain checks the whole equation's LHS, which for first-kind
    // equations is the integral expression itself (not a function) — use
    // the VIM unknown's function form instead so first-kind isn't skipped.
    if (input.lhsIsSquaredOnFunction ||
        !EquationParser.isPlainFunctionLhs(input.iterateLhs)) {
      return ResidualCheckResult.ok;
    }
    final n = highestDeliveredIterateIndex(steps);
    if (n < 1) return ResidualCheckResult.ok;

    late MathExpr fxExpr;
    try {
      fxExpr = MathExpr.parse(input.effectiveFx);
    } catch (_) {
      return ResidualCheckResult.ok;
    }

    final outer = input.outerVariable;
    final inner = input.effectiveVar;
    final split = EquationParser.splitKernelAndIntegrand(
      input.integralIntegrandExpression,
      inner,
    );

    MathExpr? kernelExpr;
    if (split.kernel.trim().isNotEmpty) {
      try {
        kernelExpr = MathExpr.parse(split.kernel);
      } catch (_) {
        return ResidualCheckResult.ok; // can't model the kernel — don't guess
      }
    }

    MathExpr? bracketExpr;
    bool needsDerivative = false;
    try {
      final prepared = _prepareBracket(
        split.yTerm,
        head: input.iterateSymbol,
        inner: inner,
      );
      needsDerivative = prepared.usedDerivative;
      bracketExpr = MathExpr.parse(prepared.expr);
    } catch (_) {
      return ResidualCheckResult.ok;
    }

    final issues = <String>[];
    String? prevExpr = _rhsOf(
      iterateResultLine(steps, 'y0', input),
      input,
    );
    prevExpr ??= input.isFirstKind ? '0' : input.effectiveFx;

    for (var k = 1; k <= n; k++) {
      final curLine = iterateResultLine(steps, 'y$k', input);
      final curExpr = _rhsOf(curLine, input);
      if (curExpr == null) {
        prevExpr = null; // can't continue the chain past a missing iterate
        continue;
      }
      if (prevExpr != null) {
        final mismatch = _checkIterate(
          k: k,
          prevExpr: prevExpr,
          curExpr: curExpr,
          input: input,
          outer: outer,
          inner: inner,
          fxExpr: fxExpr,
          kernelExpr: kernelExpr,
          bracketExpr: bracketExpr,
          needsDerivative: needsDerivative,
        );
        if (mismatch != null) issues.add(mismatch);
      }
      prevExpr = curExpr;
    }

    if (issues.isEmpty) return ResidualCheckResult.ok;
    return ResidualCheckResult(
      hasIssue: true,
      feedback: issues.join('\n'),
    );
  }

  static ({String expr, bool usedDerivative}) _prepareBracket(
    String yTermOrBracket, {
    required String head,
    required String inner,
  }) {
    var body = yTermOrBracket.trim();
    if (body.startsWith('[') && body.endsWith(']')) {
      body = body.substring(1, body.length - 1).trim();
    }
    final h = RegExp.escape(head);
    final iv = RegExp.escape(inner);

    final derivPattern = RegExp(
      'd\\s*$h\\s*\\(\\s*$iv\\s*\\)\\s*/\\s*d$iv'
      "|$h\\s*['′]\\s*\\(\\s*$iv\\s*\\)"
      '|d$h/d$iv',
      caseSensitive: false,
    );
    var usedDerivative = false;
    body = body.replaceAllMapped(derivPattern, (_) {
      usedDerivative = true;
      return '__DY__';
    });

    final funcPattern = RegExp(
      '$h\\s*\\(\\s*$iv\\s*\\)',
      caseSensitive: false,
    );
    body = body.replaceAll(funcPattern, '__Y__');

    if (body.isEmpty) body = '__Y__';
    return (expr: body, usedDerivative: usedDerivative);
  }

  static String? _rhsOf(String? line, EquationInput input) {
    if (line == null) return null;
    final h = RegExp.escape(input.iterateSymbol);
    final outer = RegExp.escape(input.outerVariable);
    final m = RegExp(
      '${h}_?\\{?\\d+\\}?\\($outer\\)\\s*=\\s*(.+)',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(line.trim());
    return m?.group(1)?.trim().split('\n').first.trim();
  }

  static String? _checkIterate({
    required int k,
    required String prevExpr,
    required String curExpr,
    required EquationInput input,
    required String outer,
    required String inner,
    required MathExpr fxExpr,
    required MathExpr? kernelExpr,
    required MathExpr bracketExpr,
    required bool needsDerivative,
  }) {
    MathExpr prevValExpr;
    MathExpr curValExpr;
    try {
      prevValExpr = MathExpr.parse(prevExpr);
      curValExpr = MathExpr.parse(curExpr);
    } catch (_) {
      return null;
    }

    num integralAt(double x0) {
      final lo = _evalLimit(input.effectiveLower, outer, x0);
      final hi = _evalLimit(input.effectiveUpper, outer, x0);
      if ((hi - lo).abs() < 1e-9) return 0;
      return _simpson(lo, hi, _simpsonIntervals, (t) {
        final yp = prevValExpr.evaluate({outer: t});
        final vars = <String, num>{inner: t, '__Y__': yp};
        if (needsDerivative) {
          final f1 = prevValExpr.evaluate({outer: t + _derivStep});
          final f2 = prevValExpr.evaluate({outer: t - _derivStep});
          vars['__DY__'] = (f1 - f2) / (2 * _derivStep);
        }
        final bracketVal = bracketExpr.evaluate(vars);
        final kernelVal =
            kernelExpr?.evaluate({outer: x0, inner: t}) ?? 1;
        return kernelVal * bracketVal;
      });
    }

    var checked = 0;
    var failed = 0;
    num worstDiff = 0;
    double? worstX;
    num? worstExpected;
    num? worstActual;

    for (final x0 in _samplePoints) {
      try {
        final integral = integralAt(x0);
        final fxVal = fxExpr.evaluate({outer: x0});
        final yPrevAtX0 = prevValExpr.evaluate({outer: x0});
        num predicted;
        if (input.isFirstKind) {
          final residualPrev = integral - fxVal;
          predicted = yPrevAtX0 - residualPrev;
        } else {
          final sign = input.effectiveIntegralSign == '-' ? -1 : 1;
          predicted = fxVal + sign * integral;
        }
        final actual = curValExpr.evaluate({outer: x0});
        if (!predicted.toDouble().isFinite || !actual.toDouble().isFinite) {
          continue;
        }
        checked++;
        final diff = (predicted - actual).abs();
        // Judge against the size of the NEW term this iteration introduces
        // (predicted − previous iterate), not the whole accumulated answer.
        // VIM corrections shrink fast each iteration, so a wrong coefficient
        // on a late, small term barely moves the total — comparing against
        // the bloated total would mask it. Comparing against the increment
        // itself flags it even when its absolute size is tiny.
        final increment = (predicted - yPrevAtX0).abs();
        final scale = 1e-9 + increment;
        if (diff > 1e-9 && diff > _relTol * scale) {
          failed++;
          if (diff > worstDiff) {
            worstDiff = diff;
            worstX = x0;
            worstExpected = predicted;
            worstActual = actual;
          }
        }
      } catch (_) {
        continue;
      }
    }

    // Require a majority (not unanimous) failure: Simpson's rule is exact
    // enough on these polynomial integrands that false positives are rare,
    // but a single sample point can land where a wrong term's contribution
    // is too small relative to that point's tolerance to register.
    if (checked == 0 || failed * 2 < checked) return null;

    final h = input.iterateSymbol;
    return '${h}_$k($outer): numeric check failed at $outer=$worstX — '
        'expected ≈${worstExpected!.toStringAsExponential(6)} but the answer gives '
        '${worstActual!.toStringAsExponential(6)} (diff ${worstDiff.toStringAsExponential(6)}). '
        'The new term introduced in this iterate (the part beyond ${h}_${k - 1}) is wrong — '
        'recompute its integral and simplification carefully.';
  }

  static double _evalLimit(String limitExpr, String outer, double x0) {
    final v = MathExpr.parse(limitExpr).evaluate({outer: x0});
    return v.toDouble();
  }

  static num _simpson(
    num lo,
    num hi,
    int intervals,
    num Function(double t) f,
  ) {
    final n = intervals.isEven ? intervals : intervals + 1;
    final h = (hi - lo) / n;
    var sum = f(lo.toDouble()).toDouble() + f(hi.toDouble()).toDouble();
    for (var i = 1; i < n; i++) {
      final t = lo + i * h;
      final coeff = i.isEven ? 2 : 4;
      sum += coeff * f(t.toDouble()).toDouble();
    }
    return sum * h / 3;
  }
}
