import 'equation_utils.dart';

/// Volterra variable roles: outer `x` for the unknown, inner `t` inside the integral.
class VolterraNotation {
  final String functionHead;
  final String outerVar;
  final String innerVar;
  final String integrand;
  /// Exact user LHS (may be `(u(x))²`, not only `u(x)`).
  final String lhs;
  /// When true, do not rewrite LHS to bare `u(x)` during step sanitization.
  final bool preserveCompoundLhs;
  /// When false, strip model-invented `J_k` correction symbols from solutions.
  final bool allowCorrectionJ;
  final String? integralLower;
  final String? integralUpper;
  final String? kernelExpr;

  const VolterraNotation({
    required this.functionHead,
    required this.outerVar,
    required this.innerVar,
    required this.integrand,
    required this.lhs,
    this.preserveCompoundLhs = false,
    this.allowCorrectionJ = false,
    this.integralLower,
    this.integralUpper,
    this.kernelExpr,
  });

  factory VolterraNotation.fromYTerm(
    String yTerm, {
    String outerVar = 'x',
    String? integrationVar,
    String? fullLhs,
  }) {
    final parts = EquationParser.parseYTerm(yTerm);
    final outer = outerVar;
    final inner =
        parts?.integrationLetter ?? integrationVar ?? 't';
    final head = parts?.functionHead ?? 'y';
    final integrand =
        parts?.integrand ?? (yTerm.trim().isNotEmpty ? yTerm.trim() : 'y($inner)');
    final lhsRaw = (fullLhs ?? '').trim();
    final lhs = lhsRaw.isNotEmpty ? lhsRaw : '$head($outer)';
    return VolterraNotation(
      functionHead: EquationParser.functionHeadFromLhs(lhs) ?? head,
      outerVar: outer,
      innerVar: inner,
      integrand: integrand,
      lhs: lhs,
      preserveCompoundLhs: !EquationParser.isPlainFunctionLhs(lhs),
    );
  }

  factory VolterraNotation.fromEquationInput(EquationInput input) {
    final base = VolterraNotation.fromYTerm(
      input.activeYTerm,
      outerVar: input.outerVariable,
      integrationVar: input.integrationArgument,
      fullLhs: input.iterateLhs,
    );
    final userLhs = input.isFirstKind && !input.lhsIsPlain
        ? input.iterateLhs
        : input.unknownLhs;
    return VolterraNotation(
      functionHead: input.iterateSymbol,
      outerVar: base.outerVar,
      innerVar: base.innerVar,
      integrand: base.integrand,
      lhs: userLhs,
      preserveCompoundLhs: !EquationParser.isPlainFunctionLhs(userLhs),
      allowCorrectionJ: EquationParser.userEquationUsesJ(input),
      integralLower: input.effectiveLower,
      integralUpper: input.effectiveUpper,
      kernelExpr: input.kernel.trim(),
    );
  }

  factory VolterraNotation.fromEquation(String equation) {
    if (equation.isEmpty) {
      return VolterraNotation.fromYTerm('y(t)');
    }
    final c = EquationParser.extractComponents(equation);
    final integrand =
        EquationParser.extractIntegrandTerm(equation) ?? c['yTerm'] ?? 'y(t)';
    final outer = _outerFromComponents(c);
    final lhsMatch = RegExp(r'^([^=+∫]+)\s*=').firstMatch(equation.trim());
    final lhs = lhsMatch?.group(1)?.trim() ?? '';
    return VolterraNotation.fromYTerm(
      integrand,
      outerVar: outer,
      integrationVar: c['integrationVar'],
      fullLhs: lhs,
    );
  }

  static String _outerFromComponents(Map<String, String> c) {
    final hi = c['upperLimit'] ?? 'x';
    if (hi.length == 1 && RegExp(r'^[a-zA-Z]$').hasMatch(hi)) return hi;
    return 'x';
  }
}
