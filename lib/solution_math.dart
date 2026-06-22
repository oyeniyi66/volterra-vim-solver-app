import 'equation_utils.dart';
import 'volterra_notation.dart';

abstract final class StepLabels {
  static const simplify = 'Simplify';
  static const solve = 'Solve';
  static const factorize = 'Factorize';
  static const expand = 'Expand';
  static const substitute = 'Substitute';
  static const rearrange = 'Rearrange';
  static const integrate = 'Integrate';
  static const differentiate = 'Differentiate';
  static const graph = 'Graph';
  static const initialGuess = 'Initial guess';
  static const finalAnswer = 'Final Answer';
  static const correct = 'Apply correction';

  static const known = {
    'simplify': simplify,
    'solve': solve,
    'factorize': factorize,
    'factorise': factorize,
    'expand': expand,
    'substitute': substitute,
    'integrate': integrate,
    'initial': initialGuess,
    'guess': initialGuess,
    'final': finalAnswer,
    'answer': finalAnswer,
    'rearrange': rearrange,
    'differentiate': differentiate,
    'graph': graph,
    'correction': correct,
    'apply correction': correct,
  };

  static String normalize(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return t;
    final key = t.toLowerCase();
    for (final e in known.entries) {
      if (key == e.key || key.contains(e.key)) return e.value;
    }
    return t[0].toUpperCase() + t.substring(1);
  }

  static String defaultForSection(String sectionKey, int index) {
    if (sectionKey == 'ans') return finalAnswer;
    if (sectionKey == 'y0') return initialGuess;
    const flow = [substitute, integrate, simplify, expand, factorize, solve];
    return flow[index % flow.length];
  }
}

abstract final class SolutionMath {
  /// Prepare raw API math for flutter_math (student-style notation).
  static String sanitizeForMathTex(
    String raw, {
    VolterraNotation? notation,
    String? unknownArgument,
    String? sectionKey,
  }) {
    var s = LatexUtils.clean(raw);
    if (s.isEmpty) return s;

    s = s.replaceAll(RegExp(r'\\{2,}'), r'\');

    // Must run before `convertSlashesToFrac` below: calculator-style root
    // grouping like `√(...)` has to become `\sqrt{...}` first, and any
    // fractional exponent's `/` must be shielded (see
    // [_protectExponentSlashes]) before the generic slash-to-frac
    // converters get a chance to reach into it.
    s = _groupBareChainedFractionalExponent(s);
    s = _bracketSqrtParens(s);
    s = _protectExponentSlashes(s);

    s = convertSlashesToFrac(s);
    s = LatexUtils.equationToLatex(s);

    s = s.replaceAllMapped(
      RegExp(r'(?<!_)y_(\d+)'),
      (m) => 'y_{${m.group(1)}}',
    );

    // Brace a bare exponent so LaTeX groups it correctly. Must try a full
    // digit run first — `[^{(\s\\]` alone only grabs ONE character, so
    // `x^10` became `x^{1}0` (a single-digit exponent "1" followed by a
    // stray literal "0"), silently turning x¹⁰ into something else
    // entirely for any two-or-more-digit exponent (the overwhelmingly
    // common case for VIM coefficients past the first couple of terms).
    s = s.replaceAllMapped(
      RegExp(r'\^([0-9]+|[^{(\s\\])'),
      (m) => '^{${m.group(1)}}',
    );

    if (!_looksLikeMath(s)) return '';

    if (notation != null) {
      s = fixBareFunctionSubscripts(s, functionHead: notation.functionHead);
    }

    s = stripNarrativeFromLatex(
      s,
      unknownArgument: unknownArgument ?? notation?.outerVar,
    );

    if (notation != null || sectionKey != null) {
      final effective = notation ??
          VolterraNotation.fromYTerm(
            'y(t)',
            outerVar: unknownArgument ?? 'x',
          );
      s = remapOuterVarMisusedAsIterate(s, effective);
      s = remapModelIterateLetter(s, effective.functionHead);
      s = fixBareFunctionSubscripts(s, functionHead: effective.functionHead);
      s = enforceUserSymbols(s, effective);
      if (effective.preserveCompoundLhs) {
        s = fixWrongAdditiveSqrtForSquaredLhs(s, effective.outerVar);
        s = _fixMissingEqualsOnIterateLine(
          s,
          effective.outerVar,
          useEquals: sectionKey == 'ans',
        );
      } else {
        s = alignVolterraNotationSafe(s, effective);
        if (sectionKey != null && sectionKey.isNotEmpty) {
          s = alignSectionIterateSymbol(s, effective, sectionKey);
          s = ensureSectionLeadingIterate(s, effective, sectionKey);
        }
      }
    }

    // Final answer is the N-th VIM iterate, not an exact closed form —
    // swap = for \approx only after every alignment pass above has run
    // (they're written assuming a plain =, so this must come last).
    if (sectionKey == 'ans') {
      s = markFinalAnswerApproximate(s);
    }

    final repaired = repairLatexForMathTex(s);
    if (repaired.isNotEmpty) return repaired;

    // History / edge API lines: keep renderable math even if alignment stripped content.
    final minimal = repairLatexForMathTex(
      convertSlashesToFrac(LatexUtils.clean(raw)),
    );
    if (minimal.isNotEmpty && _looksLikeMath(minimal)) return minimal;
    return repaired;
  }

  /// Last-mile fixes so [Math.tex] renders instead of showing raw LaTeX text.
  static String repairLatexForMathTex(String latex) {
    var s = latex.trim();
    if (s.isEmpty) return s;

    s = s.replaceAll(RegExp(r'\\{2,}'), r'\');
    s = s.replaceAll(RegExp(r'\\dfrac'), r'\frac');
    s = s.replaceAll(RegExp(r'\\tfrac'), r'\frac');
    s = s.replaceAll(RegExp(r'\\displaystyle\b'), '');
    s = s.replaceAll(RegExp(r'\\label\{[^{}]*\}'), '');
    s = s.replaceAll(RegExp(r'\\\\\s*'), ' ');

    for (final env in const [
      'align',
      'align*',
      'aligned',
      'gather',
      'gathered',
      'equation',
      'equation*',
      'split',
      'multline',
    ]) {
      s = s.replaceAll(RegExp(r'\\begin\{' + RegExp.escape(env) + r'\}'), '');
      s = s.replaceAll(RegExp(r'\\end\{' + RegExp.escape(env) + r'\}'), '');
    }
    s = s.replaceAll('&', ' ');

    // Calculator-style root grouping — `√(...)` — must become `\sqrt{...}`
    // before any other paren/fraction conversion runs, and any fractional
    // exponent's `/` must be shielded (see [_protectExponentSlashes])
    // before the generic slash-to-frac converters below get a chance to
    // reach into it. [_restoreExponentSlashes] undoes the shielding once
    // every other pass has finished, at the very end of this function.
    s = _groupBareChainedFractionalExponent(s);
    s = _bracketSqrtParens(s);
    s = _protectExponentSlashes(s);

    s = stripTemplateCorruption(s);
    s = _fixIntegralLimits(s);
    s = _convertParenNumericFractions(s);
    s = _convertParenSlashFrac(s);
    s = convertSlashesToFrac(s);
    s = _convertParenNumericFractions(s);
    s = _convertInlineNumericFractions(s);
    s = _normalizeNumericFracBraces(s);
    s = _stripRedundantFracParens(s);

    // A lone denominator paren left stranded by the `(?<!\^)` guards above,
    // e.g. `x^{6}/(60)` → `x^{6}/60`.
    s = s.replaceAllMapped(
      RegExp(r'/\((\d+)\)'),
      (m) => '/${m.group(1)}',
    );

    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])sin\s*\('),
      (_) => r'\sin(',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])cos\s*\('),
      (_) => r'\cos(',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])tan\s*\('),
      (_) => r'\tan(',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])ln\s*\('),
      (_) => r'\ln(',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])exp\s*\('),
      (_) => r'\exp(',
    );

    // Brace a bare exponent so LaTeX groups it correctly. Must try a full
    // digit run first — `[^{(\s\\]` alone only grabs ONE character, so
    // `x^10` became `x^{1}0` (a single-digit exponent "1" followed by a
    // stray literal "0"), silently turning x¹⁰ into something else
    // entirely for any two-or-more-digit exponent (the overwhelmingly
    // common case for VIM coefficients past the first couple of terms).
    s = s.replaceAllMapped(
      RegExp(r'\^([0-9]+|[^{(\s\\])'),
      (m) => '^{${m.group(1)}}',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<!_)_([0-9]+)(?![0-9{])'),
      (m) => '_{${m.group(1)}}',
    );
    s = s.replaceAll('∫', r'\int');
    s = s.replaceAllMapped(
      RegExp(r'\\int_([0-9a-zA-Z]+)\^([0-9a-zA-Z]+)'),
      (m) => r'\int_{' + m.group(1)! + r'}^{' + m.group(2)! + r'}',
    );
    s = _attachPowerToFracNumerator(s);
    s = _restoreExponentSlashes(s);
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  /// `\frac{1}{3}x^{4}` (coefficient stacked, then x⁴ trailing) →
  /// `\frac{x^{4}}{3}` so it reads "x⁴ over 3" instead of "one third,
  /// x⁴". When the numerator isn't 1, keeps it alongside the power:
  /// `\frac{2}{3}x^{4}` → `\frac{2x^{4}}{3}`.
  static String _attachPowerToFracNumerator(String s) {
    return s.replaceAllMapped(
      RegExp(r'\\frac\{(\d+)\}\{(\d+)\}\s*([a-zA-Z](?:\^\{[^{}]+\})?)'),
      (m) {
        final numerator = m.group(1)!;
        final denominator = m.group(2)!;
        final term = m.group(3)!;
        final newNumerator = numerator == '1' ? term : '$numerator$term';
        return '\\frac{$newNumerator}{$denominator}';
      },
    );
  }

  /// Continuation lines (`= …`, `+ …`) need a leading anchor for Math.tex.
  static String ensureRenderableMathFragment(String latex) {
    final t = latex.trim();
    if (t.isEmpty) return t;
    if (RegExp(r'^[=+\-]').hasMatch(t)) {
      return '\\quad $t';
    }
    return t;
  }

  /// Ordered attempts for [Math.tex] before falling back to plain text.
  static List<String> mathRenderAttempts(String latex) {
    final seen = <String>{};
    final out = <String>[];

    void add(String s) {
      final t = s.trim();
      if (t.isEmpty || seen.contains(t)) return;
      seen.add(t);
      out.add(t);
    }

    add(ensureRenderableMathFragment(repairLatexForMathTex(latex)));
    add(ensureRenderableMathFragment(
      repairLatexForMathTex(LatexUtils.equationToLatex(latex)),
    ));
    add(ensureRenderableMathFragment(
      repairLatexForMathTex(
        convertSlashesToFrac(LatexUtils.clean(latex)),
      ),
    ));
    return out;
  }

  static String _fixIntegralLimits(String s) {
    var out = s;
    out = out.replaceAllMapped(
      RegExp(r'\\int_\{([^}]+)\}\^\{([^}]+)\}'),
      (m) => '\\int_{${m.group(1)}}^{${m.group(2)}}',
    );
    out = out.replaceAllMapped(
      RegExp(r'\\int_\{([^}]+)\}\^([0-9a-zA-Z]+)(?!\})'),
      (m) => '\\int_{${m.group(1)}}^{${m.group(2)}}',
    );
    out = out.replaceAllMapped(
      RegExp(r'\\int_([0-9a-zA-Z]+)\^\{([^}]+)\}'),
      (m) => '\\int_{${m.group(1)}}^{${m.group(2)}}',
    );
    out = out.replaceAllMapped(
      RegExp(r'\\int_([0-9a-zA-Z]+)\^([0-9a-zA-Z]+)'),
      (m) => '\\int_{${m.group(1)}}^{${m.group(2)}}',
    );
    return out;
  }

  /// `(a+b)/(c)` → `\frac{(a+b)}{(c)}` when slashes remain.
  ///
  /// The `(?<!\^)` guard matters: without it, `x^(6)/(60)` (meaning x⁶,
  /// divided by 60 — the overwhelmingly common VIM coefficient pattern)
  /// gets read as `x^(6)/(60)` → `x^\frac{6}{60}`, which LaTeX renders as
  /// x raised to the power 6/60 — silently wrong math, not just a display
  /// glitch. A standalone fraction immediately after `^` is never what's
  /// intended in this app's output (roots are always written with √).
  static String _convertParenSlashFrac(String s) {
    var out = s;
    for (var pass = 0; pass < 24; pass++) {
      final m =
          RegExp(r'(?<!\^)\(([^()]+)\)\s*/\s*\(([^()]+)\)').firstMatch(out);
      if (m == null) break;
      out = out.replaceFirst(
        m.group(0)!,
        r'\frac{(' + m.group(1)! + r')}{(' + m.group(2)! + ')}',
      );
    }
    return out;
  }

  /// Removes literal `${m.group(n)}` leaked from bad raw-string replacements.
  static String stripTemplateCorruption(String s) {
    var out = s;
    out = out.replaceAll(RegExp(r'\(\$m\.group\(\d+\)\)/\(\$m\.group\(\d+\)\)'), '1/2');
    out = out.replaceAll(RegExp(r'\$m\.group\(\d+\)'), '');
    out = out.replaceAll(RegExp(r'\\frac\{\$\{m\.group\(\d+\)\}\}\{\$\{m\.group\(\d+\)\}\}'), r'\frac{1}{2}');
    out = out.replaceAll(RegExp(r'·s|…s'), '');
    out = out.replaceAll(
      RegExp(r'\\text\{(?:Repeat|All coefficients)[^}]*\}', caseSensitive: false),
      '',
    );
    out = out.replaceAll(
      RegExp(
        r'Coefficients are illustrative[^.]*\.?',
        caseSensitive: false,
      ),
      '',
    );
    return out;
  }

  /// `(2)/(3)` → `\frac{2}{3}` for clipboard/model output.
  ///
  /// Same `(?<!\^)` guard as [_convertParenSlashFrac] and for the same
  /// reason: `x^(6)/(60)` is (x⁶)/60, never x^(6/60).
  static String _convertParenNumericFractions(String s) {
    var out = s;
    for (var i = 0; i < 32; i++) {
      final next = out.replaceAllMapped(
        RegExp(r'(?<!\^)\(\s*(\d+)\s*\)\s*/\s*\(\s*(\d+)\s*\)'),
        (m) => '\\frac{${m.group(1)}}{${m.group(2)}}',
      );
      if (next == out) break;
      out = next;
    }
    return out;
  }

  /// `\frac{(4)}{(15)}` → `\frac{4}{15}` after generic paren-frac pass.
  static String _normalizeNumericFracBraces(String s) {
    return s.replaceAllMapped(
      RegExp(r'\\frac\{\((\d+)\)\}\{\((\d+)\)\}'),
      (m) => '\\frac{${m.group(1)}}{${m.group(2)}}',
    );
  }

  /// Replaces every `marker(...)` with `build(innerContent)`, where the
  /// matching close paren is found by depth counting rather than regex.
  ///
  /// Regex cannot express "balanced parens" for arbitrarily nested or
  /// arbitrarily long content, so calculator-style grouping such as
  /// `^(5/2)`, `^((a+b)/2)`, or `√(x + (4/15)x^(5/2))` cannot be converted
  /// to braced LaTeX with a single `RegExp` no matter how it's written —
  /// this scans character by character instead, and recurses into the
  /// matched content so nested groups (e.g. a power inside a root) are
  /// also converted.
  static String _replaceMarkerParens(
    String s,
    String marker,
    String Function(String inner) build,
  ) {
    final buffer = StringBuffer();
    var i = 0;
    while (i < s.length) {
      if (i + marker.length <= s.length && s.startsWith(marker, i)) {
        var j = i + marker.length;
        while (j < s.length && s[j] == ' ') {
          j++;
        }
        if (j < s.length && s[j] == '(') {
          var depth = 0;
          var k = j;
          for (; k < s.length; k++) {
            if (s[k] == '(') {
              depth++;
            } else if (s[k] == ')') {
              depth--;
              if (depth == 0) break;
            }
          }
          if (k < s.length && depth == 0) {
            final inner = s.substring(j + 1, k);
            buffer.write(build(_replaceMarkerParens(inner, marker, build)));
            i = k + 1;
            continue;
          }
        }
      }
      buffer.write(s[i]);
      i++;
    }
    return buffer.toString();
  }

  /// Placeholder standing in for the `/` inside a fractional exponent while
  /// the rest of the pipeline runs — see [_protectExponentSlashes].
  static const _exponentSlashPlaceholder = '@@VIMFRACSLASH@@';

  /// Index just past the delimiter matching the opener at [start] (which
  /// must be `s[start] == '(' ` or `'{'`), counting nested occurrences of
  /// that same delimiter. Returns -1 if unmatched.
  static int _matchingCloseIndex(String s, int start) {
    final open = s[start];
    final close = open == '(' ? ')' : '}';
    var depth = 0;
    for (var k = start; k < s.length; k++) {
      if (s[k] == open) {
        depth++;
      } else if (s[k] == close) {
        depth--;
        if (depth == 0) return k;
      }
    }
    return -1;
  }

  /// `x^9/2/9` (a bare, ungrouped chain of two slashes right after a power,
  /// with no parens or braces at all) is how the model sometimes writes
  /// "x to the 9/2, divided by 9" for these intermediate integral-evaluation
  /// lines. A chain of exactly two slashes right after `^` always binds the
  /// first pair to the exponent and leaves the third number as a separate,
  /// outer division — re-introduces literal parens around the exponent so
  /// [_protectExponentSlashes] below picks it up the same way it would an
  /// explicitly parenthesised `x^(9/2)`. A single slash after a bare
  /// exponent (`x^6/60`) is left untouched — that is unambiguously
  /// "x^6, divided by 60", not a fractional power.
  static String _groupBareChainedFractionalExponent(String s) {
    return s.replaceAllMapped(
      RegExp(r'\^(\d+)/(\d+)/(\d+)'),
      (m) => '^(${m.group(1)}/${m.group(2)})/${m.group(3)}',
    );
  }

  /// Normalizes `^(...)` to `^{...}` and protects a fractional exponent's
  /// `/` from later generic slash-to-`\frac` conversion.
  ///
  /// `x^(5/2)` must render as flat `x^{5/2}` (a fractional power), not as a
  /// stacked fraction raised to a power — but the generic slash converters
  /// that run later in this pipeline cannot tell a fractional exponent's
  /// `/` apart from an ordinary division `/` elsewhere on the line. Without
  /// this guard, those converters reach into the exponent (braced or not)
  /// and mangle it before [Math.tex] ever sees it. [_restoreExponentSlashes]
  /// undoes the placeholder as the very last step of the pipeline.
  static String _protectExponentSlashes(String s) {
    final buffer = StringBuffer();
    var i = 0;
    while (i < s.length) {
      if (s[i] == '^' &&
          i + 1 < s.length &&
          (s[i + 1] == '(' || s[i + 1] == '{')) {
        final end = _matchingCloseIndex(s, i + 1);
        if (end != -1) {
          final inner = s.substring(i + 2, end);
          final guarded = inner.replaceAll('/', _exponentSlashPlaceholder);
          buffer.write('^{$guarded}');
          i = end + 1;
          continue;
        }
      }
      buffer.write(s[i]);
      i++;
    }
    return buffer.toString();
  }

  static String _restoreExponentSlashes(String s) =>
      s.replaceAll(_exponentSlashPlaceholder, '/');

  /// `√(...)` → `\sqrt{...}`, for any radicand complexity (multiple terms,
  /// nested parens, etc.) — the model frequently writes a literal `√`
  /// followed by a parenthesised group instead of `\sqrt{...}`, which
  /// `Math.tex` cannot interpret as a radical at all.
  static String _bracketSqrtParens(String s) =>
      _replaceMarkerParens(s, '√', (inner) => '\\sqrt{$inner}');

  /// `(\frac{4}{15})` → `\frac{4}{15}` — once a bare numeric fraction has
  /// been converted to `\frac{}{}`, a literal pair of parens still wrapped
  /// around it is redundant clutter, not a grouping LaTeX needs.
  static String _stripRedundantFracParens(String s) {
    return s.replaceAllMapped(
      RegExp(r'\(\s*(\\frac\{[^{}]+\}\{[^{}]+\})\s*\)'),
      (m) => m.group(1)!,
    );
  }

  /// `2/6`, `x/15` (not already `\frac`) → stacked fractions.
  ///
  /// Both branches need the `(?<!\^)` guard for the same reason as
  /// [_convertParenSlashFrac] and [_convertParenNumericFractions]:
  /// `x^4/90` means `(x^4)/90`, never a fractional exponent — without the
  /// guard, this is the one fraction-conversion pass that's reached when
  /// [convertSlashesToFrac] declines to touch content inside an enclosing
  /// `\sqrt{...}` (or other brace group), and it would otherwise produce
  /// `x^\frac{4}{90}` (x raised to the power 4/90) instead.
  static String _convertInlineNumericFractions(String s) {
    if (s.contains(r'\frac{')) {
      return s.replaceAllMapped(
        RegExp(r'(?<!\^)(?<!\\frac\{)(?<!\d)(\d+)\s*/\s*(\d+)(?!\})'),
        (m) => '\\frac{${m.group(1)}}{${m.group(2)}}',
      );
    }
    return s.replaceAllMapped(
      RegExp(r'(?<!\^)(?<![\w\\])(\d+)\s*/\s*(\d+)(?![\w/])'),
      (m) => '\\frac{${m.group(1)}}{${m.group(2)}}',
    );
  }

  /// LaTeX iterate symbol for section [sectionKey] (e.g. `y_{2}(x)`).
  static String iterateLhsForSection(
    String sectionKey,
    VolterraNotation n,
  ) {
    final k = _sectionIterateIndex(sectionKey);
    if (k == null) return '';
    return _iterateLhsTeX(n.functionHead, n.outerVar, k);
  }

  static int? _sectionIterateIndex(String sectionKey) {
    if (sectionKey == 'ans') return null;
    if (sectionKey == 'y0') return 0;
    final m = RegExp(r'^y(\d+)$').firstMatch(sectionKey);
    return m != null ? int.parse(m.group(1)!) : null;
  }

  static String _iterateLhsTeX(String head, String outer, int k) {
    final h = head.trim();
    final x = outer.trim();
    if (k == 0) return '${h}_0($x)';
    return '${h}_{$k}($x)';
  }

  /// In ##SECTION:y0 / y1 / …, bare `u(x)` (or `y(x)`) becomes `u_k(x)` for that iteration.
  /// Final answer section keeps `u(x)`.
  static String alignSectionIterateSymbol(
    String latex,
    VolterraNotation n,
    String sectionKey,
  ) {
    if (sectionKey == 'ans') return latex;

    final int k;
    if (sectionKey == 'y0') {
      k = 0;
    } else {
      final m = RegExp(r'^y(\d+)$').firstMatch(sectionKey);
      if (m == null) return latex;
      k = int.parse(m.group(1)!);
    }

    final h = n.functionHead.trim();
    final outer = n.outerVar.trim();
    if (h.isEmpty || outer.isEmpty) return latex;

    final esc = RegExp.escape(h);
    final outerEsc = RegExp.escape(outer);
    final indexed = k == 0 ? '${h}_0($outer)' : '${h}_{$k}($outer)';

    String replaceBareHead(String input, String headPattern) {
      return input.replaceAllMapped(
        RegExp(headPattern + r'(?:_\{?(\d+)\}?)?\(' + outerEsc + r'\)'),
        (m) => m.group(1) == null ? indexed : m.group(0)!,
      );
    }

    var s = replaceBareHead(latex, esc);
    if (h != 'y') {
      s = replaceBareHead(s, r'(?<![A-Za-z_])y');
    }
    if (h != 'J' && !n.allowCorrectionJ) {
      s = _replaceSectionMisplacedJIterate(
        s,
        indexed,
        k,
        outerEsc,
        allowCorrectionJ: false,
      );
    } else if (h != 'J') {
      s = _replaceSectionMisplacedJIterate(
        s,
        indexed,
        k,
        outerEsc,
        allowCorrectionJ: true,
      );
    }
    return s;
  }

  /// Model sometimes labels iterates `J_k` / `Jo` instead of [functionHead]_k.
  static String _replaceSectionMisplacedJIterate(
    String latex,
    String indexed,
    int k,
    String outerEsc, {
    required bool allowCorrectionJ,
  }) {
    final idx = k == 0 ? '0' : '$k';
    var s = latex;
    final assign = RegExp(
      '^J_\\{?' + idx + r'\}?\(' + outerEsc + r'\)\s*=\s*(.*)$',
    );
    final m = assign.firstMatch(s);
    if (m != null &&
        (!allowCorrectionJ || !_isJCorrectionRhs(m.group(1)!))) {
      s = s.replaceFirst(assign, '$indexed = ${m.group(1)}');
    }
    s = s.replaceFirstMapped(
      RegExp('^J_\\{?' + idx + r'\}?\(' + outerEsc + r'\)\s*\\approx'),
      (_) => '$indexed \\approx',
    );
    return s;
  }

  /// Ensures each step begins with `y_k(x) =` for that section (not bare `=` or `y(x)`).
  static String ensureSectionLeadingIterate(
    String latex,
    VolterraNotation n,
    String sectionKey,
  ) {
    if (sectionKey == 'ans') return latex;

    final k = _sectionIterateIndex(sectionKey);
    if (k == null) return latex;

    var s = latex.trim();
    if (s.isEmpty) return latex;

    final h = RegExp.escape(n.functionHead.trim());
    final outer = RegExp.escape(n.outerVar.trim());
    final lhs = _iterateLhsTeX(n.functionHead, n.outerVar, k);

    if (RegExp(r'^\s*=').hasMatch(s)) {
      return '$lhs $s';
    }

    final wrongIndexLhs = RegExp(
      '^$h' r'_\{?(\d+)\}?\(' + outer + r'\)\s*=',
    );
    final wrong = wrongIndexLhs.firstMatch(s);
    if (wrong != null) {
      final found = int.tryParse(wrong.group(1)!);
      if (found != k) {
        return s.replaceFirst(wrongIndexLhs, '$lhs =');
      }
      return s;
    }

    final bareLhs = RegExp('^$h\\(' + outer + r'\)\s*=');
    if (bareLhs.hasMatch(s)) {
      return s.replaceFirst(RegExp('^$h\\(' + outer + r'\)'), lhs);
    }

    final wrongJ = RegExp('^J_\\{?(\\d+)\\}?\\(' + outer + r'\)\s*=');
    final jWrong = wrongJ.firstMatch(s);
    if (jWrong != null) {
      final found = int.tryParse(jWrong.group(1)!);
      if (found == k) {
        final rhs = s.substring(jWrong.end).trimLeft();
        if (!n.allowCorrectionJ || !_isJCorrectionRhs(rhs)) {
          return s.replaceFirst(wrongJ, '$lhs =');
        }
      }
    }

    return s;
  }

  /// `u1` → `u_{1}` for the user's iterate head (and legacy `y` only).
  static String fixBareFunctionSubscripts(
    String s, {
    required String functionHead,
  }) {
    final heads = <String>{functionHead.trim(), 'y'};
    for (final h in heads) {
      if (h.isEmpty) continue;
      final esc = RegExp.escape(h);
      s = s.replaceAllMapped(
        RegExp(r'(?<![A-Za-z\\])' + esc + r'(\d+)(?![0-9A-Za-z{])'),
        (m) => '${h}_{${m.group(1)}}',
      );
      s = s.replaceAllMapped(
        RegExp(r'(?<![A-Za-z\\])' + esc + r'_(\d+)(?!\{)'),
        (m) => '${h}_{${m.group(1)}}',
      );
    }
    return s;
  }

  /// Enforces user symbols: strips model-invented `J_k` unless allowed by the equation.
  static String enforceUserSymbols(String latex, VolterraNotation n) {
    if (n.allowCorrectionJ) {
      return _fixMisusedJAsIterate(latex, n);
    }
    return _eliminateCorrectionJNotation(latex, n);
  }

  /// When the user equation already uses `J`, keep correction `J_{k}`; fix iterate misuse.
  static String _fixMisusedJAsIterate(
    String latex,
    VolterraNotation n, {
    bool preserveCorrectionJ = true,
  }) {
    final h = n.functionHead.trim();
    if (h.isEmpty || h == 'J') return latex;

    final outer = n.outerVar.trim();
    if (outer.isEmpty) return latex;

    final escO = RegExp.escape(outer);
    var s = latex;

    s = s.replaceAllMapped(
      RegExp(r'\bJ\s*o\s*\(\s*' + escO + r'\s*\)', caseSensitive: false),
      (_) => preserveCorrectionJ ? 'J_0($outer)' : '${h}_0($outer)',
    );

    String indexed(int k) =>
        k == 0 ? '${h}_0($outer)' : '${h}_{$k}($outer)';

    s = s.replaceAllMapped(
      RegExp(
        r'\(\s*J_\{?(\d+)\}?\s*\(\s*' +
            escO +
            r'\s*\)\s*\)\s*(\^|\^\{)\s*2',
      ),
      (m) => '(${indexed(int.parse(m.group(1)!))})${m.group(2)}2',
    );

    s = s.replaceAllMapped(
      RegExp(
        r'(?<![A-Za-z0-9_+\\{])J_\{?(\d+)\}?\s*\(\s*' +
            escO +
            r'\s*\)\s*(\\approx)\s*',
      ),
      (m) => '${indexed(int.parse(m.group(1)!))} ${m.group(2)} ',
    );

    s = s.replaceAllMapped(
      RegExp(
        r'^J_\{?(\d+)\}?\s*\(\s*' + escO + r'\s*\)\s*=\s*(.*)$',
      ),
      (m) {
        final rhs = m.group(2)!.trimLeft();
        if (preserveCorrectionJ && _isJCorrectionRhs(rhs)) return m.group(0)!;
        if (!_isJIterateMisuseRhs(rhs)) return m.group(0)!;
        return '${indexed(int.parse(m.group(1)!))} = $rhs';
      },
    );

    return s;
  }

  /// Removes `J_k` invented by the model; uses ∫ template or iterate head [functionHead].
  static String _eliminateCorrectionJNotation(String latex, VolterraNotation n) {
    final h = n.functionHead.trim();
    if (h.isEmpty || h == 'J') return latex;

    final outer = n.outerVar.trim();
    if (outer.isEmpty) return latex;

    final escO = RegExp.escape(outer);
    var s = _fixMisusedJAsIterate(latex, n, preserveCorrectionJ: false);

    s = s.replaceAllMapped(
      RegExp(
        r'J_\{?(\d+)\}?\s*\(\s*' + escO + r'\s*\)\s*=\s*(?=(?:\\int|∫))',
      ),
      (_) => '',
    );

    final lo = n.integralLower;
    final hi = n.integralUpper;
    final ker = n.kernelExpr;
    final inner = n.innerVar.trim();
    if (lo != null &&
        hi != null &&
        ker != null &&
        ker.isNotEmpty &&
        inner.isNotEmpty) {
      final integ = r'\int_{' + lo + r'}^{' + hi + r'} ' + ker + r'\,d' + inner;
      s = s.replaceAllMapped(
        RegExp(r'J_\{?(\d+)\}?\s*\(\s*' + escO + r'\s*\)'),
        (_) => integ,
      );
    } else {
      s = s.replaceAllMapped(
        RegExp(r'J_\{?(\d+)\}?\s*\(\s*' + escO + r'\s*\)'),
        (m) {
          final k = int.parse(m.group(1)!);
          return k == 0 ? '${h}_0($outer)' : '${h}_{$k}($outer)';
        },
      );
    }

    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])J(\d+)\b'),
      (m) => '${h}_{${m.group(1)}}',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z\\])J\s*o\b', caseSensitive: false),
      (_) => '${h}_0',
    );

    return s;
  }

  static bool _isJCorrectionRhs(String rhs) {
    final r = rhs.trimLeft();
    if (r.startsWith(r'\int') || r.startsWith('∫')) return true;
    if (RegExp(r'^\\frac|^[\d(+-]').hasMatch(r)) return true;
    return false;
  }

  static bool _isJIterateMisuseRhs(String rhs) {
    final r = rhs.trimLeft();
    if (r.startsWith(r'\sqrt') || r.startsWith('√')) return true;
    if (r.contains(r'\approx')) return true;
    return false;
  }

  /// Model sometimes uses the outer variable (e.g. x₀(t)) instead of y₀(x).
  static String remapOuterVarMisusedAsIterate(
    String latex,
    VolterraNotation n,
  ) {
    final outer = n.outerVar.trim();
    final inner = n.innerVar.trim();
    final h = n.functionHead.trim();
    if (outer.isEmpty || h.isEmpty || outer == h) return latex;

    var s = latex;
    final escO = RegExp.escape(outer);
    final escI = RegExp.escape(inner);

    for (var d = 0; d < 12; d++) {
      s = s.replaceAll('${outer}_$d($inner)', '${h}_$d($outer)');
      s = s.replaceAll('${outer}_{$d}($inner)', '${h}_{$d}($outer)');
    }
    s = s.replaceAllMapped(
      RegExp('(?<![A-Za-z\\\\])' + escO + r'_\{?(\d+)\}?\(' + escI + r'\)'),
      (m) => '${h}_${m.group(1)}($outer)',
    );

    // Final answer: x(t) = … → y(x) = …
    s = s.replaceAllMapped(
      RegExp('^' + escO + r'\s*\(\s*' + escI + r'\s*\)\s*='),
      (_) => '$h($outer) =',
    );
    s = s.replaceAllMapped(
      RegExp('^' + escO + r'_\{?(\d+)\}?\s*\(\s*' + escI + r'\s*\)\s*='),
      (m) => '${h}_${m.group(1)}($outer) =',
    );

    // x_k(x) → y_k(x) when outer was misused as iterate head
    if (outer != h) {
      for (var d = 0; d < 12; d++) {
        s = s.replaceAll('${outer}_$d($outer)', '${h}_$d($outer)');
        s = s.replaceAll('${outer}_{$d}($outer)', '${h}_{$d}($outer)');
      }
      s = s.replaceAllMapped(
        RegExp('(?<![A-Za-z\\\\])' + escO + r'_\{?(\d+)\}?\(' + escO + r'\)'),
        (m) => '${h}_${m.group(1)}($outer)',
      );
    }

    return s;
  }

  /// When the model writes y_n but the user chose u(t), u(x), etc.
  static String remapModelIterateLetter(String latex, String functionHead) {
    final h = functionHead.trim();
    if (h.isEmpty || h == 'y') return latex;

    var s = latex;
    for (var d = 0; d < 10; d++) {
      s = s.replaceAll('y_$d', '${h}_$d');
      s = s.replaceAll('y_{$d}', '${h}_{$d}');
    }
    s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z])y_\{?(\d+)\}?'),
      (m) => '${h}_${m.group(1)}',
    );
    return s;
  }

  /// Aligns y_n(outer) outside ∫; leaves the integrand y_n(inner) unchanged.
  static String alignVolterraNotationSafe(String latex, VolterraNotation n) {
    // Do not use \int\b — underscore after int is a word char (\int_0^x).
    final intToken = RegExp(r'\\int|∫');
    if (!intToken.hasMatch(latex)) {
      return alignVolterraNotation(latex, n);
    }

    final out = StringBuffer();
    var cursor = 0;
    for (final m in intToken.allMatches(latex)) {
      if (m.start > cursor) {
        out.write(alignVolterraNotation(latex.substring(cursor, m.start), n));
      }
      final intEnd = _integralExpressionEnd(latex, m.end, n.innerVar);
      out.write(latex.substring(m.start, intEnd));
      cursor = intEnd;
    }
    if (cursor < latex.length) {
      out.write(alignVolterraNotation(latex.substring(cursor), n));
    }
    return out.toString();
  }

  /// End index after ∫ … d(innerVar) (keeps integrand y_n(inner) intact).
  static int _integralExpressionEnd(String s, int afterIntToken, String innerVar) {
    final v = RegExp.escape(innerVar.isNotEmpty ? innerVar : 't');
    final tail = RegExp(
      r'(?:\\,\s*|\s+)d' + v + r'\b',
    ).firstMatch(s.substring(afterIntToken));
    return tail != null ? afterIntToken + tail.end : s.length;
  }

  /// Iterates/final use outer (x); integrand inside ∫ stays inner (t).
  static String alignVolterraNotation(String latex, VolterraNotation n) {
    final outer = n.outerVar.trim();
    final inner = n.innerVar.trim();
    if (outer.isEmpty || inner.isEmpty || outer == inner) return latex;

    var s = latex;
    final h = n.functionHead;
    final esc = RegExp.escape(h);

    for (var d = 0; d < 10; d++) {
      s = s.replaceAll('${h}_$d($inner)', '${h}_$d($outer)');
      s = s.replaceAll('${h}_{$d}($inner)', '${h}_{$d}($outer)');
    }
    s = s.replaceAllMapped(
      RegExp('$esc' r'_\{?(\d+)\}?\(' + RegExp.escape(inner) + r'\)'),
      (m) => '${h}_${m.group(1)}($outer)',
    );
    s = s.replaceAllMapped(
      RegExp('(^|\\s)' + esc + r'\(' + RegExp.escape(inner) + r'\)\s*='),
      (m) => '${m.group(1)}$h($outer)=',
    );
    return s;
  }

  /// Remove \\text{...} and leading English so boxes show math only.
  static String stripNarrativeFromLatex(String s, {String? unknownArgument}) {
    var out = s.replaceAll(RegExp(r'\\text\{[^{}]*\}'), '').trim();
    out = out.replaceAll(RegExp(r'\\mathrm\{[^{}]*\}'), '').trim();

    final arg = unknownArgument ?? 'x';
    final argEsc = RegExp.escape(arg);
    final mathStart = RegExp(
      r'(J_\{?\d+\}?\s*\(' +
          argEsc +
          r'\)|J\s*o\s*\(' +
          argEsc +
          r'\)|[a-zA-Z](?:\^[\d{}]+)?_\{?\d+\}?\s*\(' +
          argEsc +
          r'\)|[a-zA-Z](?:\^[\d{}]+)?\(' +
          argEsc +
          r'\)|\\int|∫)',
      caseSensitive: false,
    );
    final m = mathStart.firstMatch(out);
    if (m != null && m.start > 0) {
      final prefix = out.substring(0, m.start).trim();
      // Keep leading "(" on "(y(x))²" — prefix "(" has no letters and is not prose.
      final hasLetters = RegExp(r'[a-zA-Z]').hasMatch(prefix);
      if (hasLetters &&
          RegExp(r'^[a-zA-Z\s,;:.()\-–—]+$', caseSensitive: false)
              .hasMatch(prefix)) {
        out = out.substring(m.start).trim();
      }
    }

    // Drop leading "So / Thus / Hence / Now / Then …" before an equation.
    out = out.replaceFirst(
      RegExp(
        r'^(?:so|thus|hence|now|then|therefore|we|this|next|here)\b[^=∫\\]*',
        caseSensitive: false,
      ),
      '',
    ).trim();

    return out;
  }

  static bool _looksLikeMath(String s) {
    final t = s.trim();
    if (t.length < 2) return false;
    if (RegExp(r'^=\s*$').hasMatch(t)) return false;
    if (RegExp(r'^[\s=+\-]+$').hasMatch(t)) return false;
    return true;
  }

  /// Split at top-level `=` for student-style continuation lines.
  /// e.g. `y_1(x)=a+b = c` → [`y_1(x)=a+b`, `= c`]
  static List<String> splitEquationChain(String latex) {
    final s = latex.trim();
    if (s.isEmpty) return const [];

    final equalsAt = <int>[];
    var braces = 0;
    var parens = 0;

    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '{') {
        braces++;
      } else if (c == '}') {
        braces = braces > 0 ? braces - 1 : 0;
      } else if (c == '(') {
        parens++;
      } else if (c == ')') {
        parens = parens > 0 ? parens - 1 : 0;
      } else if (c == '=' && braces == 0 && parens == 0) {
        if (i > 0 && '<>!:'.contains(s[i - 1])) continue;
        if (i + 1 < s.length && s[i + 1] == '=') continue;
        equalsAt.add(i);
      }
    }

    if (equalsAt.length <= 1) return [s];

    final lines = <String>[];
    lines.add(s.substring(0, equalsAt[1]).trim());
    for (var k = 1; k < equalsAt.length; k++) {
      final start = equalsAt[k];
      final end = k + 1 < equalsAt.length ? equalsAt[k + 1] : s.length;
      final segment = s.substring(start, end).trim();
      if (segment.isNotEmpty) lines.add(segment);
    }
    return lines.where((l) => l.isNotEmpty).toList();
  }

  static String toReadablePlain(String latex) {
    var s = repairLatexForMathTex(latex);
    while (s.contains(r'\frac{')) {
      s = s.replaceAllMapped(
        RegExp(
            r'\\frac\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}'),
        (m) => '(${m.group(1)!})/(${m.group(2)!})',
      );
    }
    return s
        .replaceAll(r'\int', '∫')
        .replaceAll(r'\sin', 'sin')
        .replaceAll(r'\cos', 'cos')
        .replaceAll(r'\tan', 'tan')
        .replaceAll(r'\ln', 'ln')
        .replaceAll(r'\exp', 'exp')
        .replaceAll(r'\sqrt', '√')
        .replaceAll(r'\left', '')
        .replaceAll(r'\right', '')
        .replaceAll(r'\quad', ' ')
        .replaceAll(r'\cdot', '·')
        .replaceAll(r'\times', '×')
        .replaceAllMapped(RegExp(r'\\[a-zA-Z]+'), (_) => '')
        .replaceAll('{', '')
        .replaceAll('}', '')
        .replaceAll(r'\,', ' ')
        .replaceAll(RegExp(r'_\{([^}]+)\}'), r'_$1')
        .replaceAll(RegExp(r'\^\{([^}]+)\}'), r'^$1')
        .replaceAll('\\', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String inferLabel({
    required String? apiLabel,
    required String sectionKey,
    required int stepIndexInSection,
  }) {
    if (apiLabel != null && apiLabel.trim().isNotEmpty) {
      return StepLabels.normalize(apiLabel);
    }
    return StepLabels.defaultForSection(sectionKey, stepIndexInSection);
  }

  // NOTE: a previous helper here, _fixExponentParenFractions, merged any
  // "base^(N)/(D)" or "base^N/D" into a single fractional exponent
  // "base^{N/D}". That's only correct for a genuine fractional power
  // (e.g. a square root written as x^(1/2)) — which this app's prompts
  // never ask for (roots are always written with √) — and it silently
  // corrupted the overwhelmingly common case of "(monomial^N) / D", e.g.
  // turning the coefficient x^12/151200 into "x raised to the power
  // 12/151200", a tiny and completely wrong exponent. Removed rather than
  // patched: there is no reliable way to tell the two patterns apart from
  // the digits alone, and this app's domain only ever produces the second.

  /// Fixes corrupted sqrt/equals the model sometimes emits (e.g. `√= = √x`).
  static String repairCommonArtifacts(String s) {
    var out = s.trim();
    if (out.isEmpty) return out;

    out = out.replaceAll(RegExp(r'√\s*=\s*=\s*√'), '√');
    out = out.replaceAll(RegExp(r'√\s*=\s*=\s*'), '');
    out = out.replaceAll(RegExp(r'√\s*=\s*'), '');
    out = out.replaceAll(RegExp(r'\\sqrt\{\s*=\s*'), r'\sqrt{');
    out = out.replaceAllMapped(
      RegExp(r'\\sqrt\{\s*\\sqrt\{([^}]+)\}\s*\}'),
      (m) => r'\sqrt{${m.group(1)}}',
    );
    out = out.replaceAll(RegExp(r'√\s*√'), '√');
    out = out.replaceAll(RegExp(r'=\s*=\s*'), '=');
    out = out.replaceAll(RegExp(r'\\approx\s*='), r'\approx');
    out = out.replaceAllMapped(
      RegExp(r'(\)\s*=\s*)=\s*'),
      (m) => m.group(1)!,
    );
    out = out.replaceAll(RegExp(r'\s{2,}'), ' ');
    return out.trim();
  }

  /// Normalize API quirks: sqrt, missing `=`, leaked markers (before display).
  static String normalizeVolterraStepLine(
    String raw, {
    required String sectionKey,
    VolterraNotation? notation,
  }) {
    var s = raw.trim();
    if (s.isEmpty) return s;

    if (RegExp(r'^##', caseSensitive: false).hasMatch(s)) return '';
    if (RegExp(r'^LABEL\s*:', caseSensitive: false).hasMatch(s)) return '';

    s = repairCommonArtifacts(s);
    s = _unicodeSqrtToLatex(s);
    s = repairCommonArtifacts(s);

    final outer = notation?.outerVar ?? 'x';
    final preserveSq = notation?.preserveCompoundLhs ?? false;

    s = _fixMissingEqualsOnIterateLine(
      s,
      outer,
      useEquals: sectionKey == 'ans',
    );
    if (preserveSq) {
      s = fixWrongAdditiveSqrtForSquaredLhs(s, outer);
    }

    if (notation != null) {
      s = fixBareFunctionSubscripts(s, functionHead: notation.functionHead);
      s = enforceUserSymbols(s, notation);
    }

    return s.trim();
  }

  static String _fixMissingEqualsOnIterateLine(
    String s,
    String outer, {
    bool useEquals = false,
  }) {
    final escO = RegExp.escape(outer);
    if (RegExp(r'\(' + escO + r'\)\s*(?:=|\\approx)').hasMatch(s)) {
      return s;
    }
    final head = RegExp(
      r'^((?:[A-Za-z]_\{?\d+\}?|[A-Za-z]))\(' + escO + r'\)\s+(?!=)(.+)$',
    ).firstMatch(s);
    if (head == null) return s;
    final tail = head.group(2)!.trim();
    if (!tail.contains(r'\sqrt') &&
        !tail.contains('√') &&
        !RegExp(r'\\frac|[0-9]').hasMatch(tail)) {
      return s;
    }
    final op = useEquals ? '=' : r'\approx';
    return '${head.group(1)}($outer) $op $tail';
  }

  /// `u_k(x)=\sqrt{x}+\frac{4}{15}x^{5/2}` → `u_k(x)=\sqrt{x+\frac{4}{15}x^{5/2}}`.
  /// Skips binomial lines that use `\approx`.
  static String fixWrongAdditiveSqrtForSquaredLhs(String s, String outer) {
    if (RegExp(r'\\approx|≈').hasMatch(s)) return s;

    var t = _unicodeSqrtToLatex(s.trim());
    final escO = RegExp.escape(outer);
    final head = r'((?:[A-Za-z](?:_\{?\d+\}?)?))';
    final sqrtOuter = r'(?:\\sqrt\{\s*' +
        escO +
        r'\s*\}|\\sqrt\s*' +
        escO +
        r'\b|√\s*\{?\s*' +
        escO +
        r'\s*\}?)';
    final m = RegExp(
      '^' + head + r'\(' + escO + r'\)\s*=\s*' + sqrtOuter + r'\s*\+(.+)$',
    ).firstMatch(t);
    if (m == null) return t;
    final rest = m.group(2)!.trim();
    if (rest.contains(r'\sqrt') ||
        rest.contains('√') ||
        rest.contains('∫') ||
        rest.contains(r'\int')) {
      return t;
    }
    return '${m.group(1)}($outer) = \\sqrt{$outer + $rest}';
  }

  /// After `(u_k)² = f + A`, fix the next exact `u_k = √f + A` line using addend [A].
  static List<String> repairSquaredLhsExactLines(
    List<String> steps, {
    required String functionHead,
    required String outerVar,
  }) {
    final h = RegExp.escape(functionHead.trim());
    final o = RegExp.escape(outerVar.trim());
    final out = <String>[];
    String? pendingAddend;

    for (final line in steps) {
      final t = line.trim();
      if (t.toLowerCase().startsWith('##section:')) {
        pendingAddend = null;
        out.add(line);
        continue;
      }
      if (t.isEmpty || t.startsWith('##')) {
        out.add(line);
        continue;
      }

      final sq = RegExp(
        r'\(\s*' +
            h +
            r'_\{?\d+\}?\s*\(\s*' +
            o +
            r'\s*\)\s*\)\s*(?:\^|\^\{)\s*2\s*=\s*.+\+\s*(.+)$',
      ).firstMatch(t);
      if (sq != null) {
        pendingAddend = sq.group(1)!.trim();
        out.add(line);
        continue;
      }

      if (pendingAddend != null) {
        var fixed = _mergeSqrtWithSquaredAddend(
          t,
          outerVar,
          pendingAddend,
        );
        fixed = fixWrongAdditiveSqrtForSquaredLhs(fixed, outerVar);
        if (fixed != t) {
          pendingAddend = null;
          out.add(fixed);
          continue;
        }
      }

      out.add(fixWrongAdditiveSqrtForSquaredLhs(t, outerVar));
    }
    return out;
  }

  static String _mergeSqrtWithSquaredAddend(
    String line,
    String outer,
    String addend,
  ) {
    if (RegExp(r'\\approx|≈').hasMatch(line)) return line;
    final escO = RegExp.escape(outer);
    final head = r'((?:[A-Za-z](?:_\{?\d+\}?)?))';
    final sqrtOuter = r'(?:\\sqrt\{\s*' +
        escO +
        r'\s*\}|\\sqrt\s*' +
        escO +
        r'\b|√\s*\{?\s*' +
        escO +
        r'\s*\}?)';
    final m = RegExp(
      '^' + head + r'\(' + escO + r'\)\s*=\s*' + sqrtOuter + r'\s*\+(.+)$',
    ).firstMatch(_unicodeSqrtToLatex(line.trim()));
    if (m == null) return line;
    final rest = m.group(2)!.trim();
    if (!_addendsMatch(rest, addend)) return line;
    return '${m.group(1)}($outer) = \\sqrt{$outer + $addend}';
  }

  static bool _addendsMatch(String a, String b) {
    String norm(String s) => convertSlashesToFrac(s)
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll(r'\frac', 'f')
        .replaceAll('{', '')
        .replaceAll('}', '');
    final na = norm(a);
    final nb = norm(b);
    return na == nb || na.contains(nb) || nb.contains(na);
  }

  static String _unicodeSqrtToLatex(String s) {
    var out = _bracketSqrtParens(s);
    out = out.replaceAllMapped(
      RegExp(r'√\s*\{([^}]*)\}'),
      (m) => '\\sqrt{${m.group(1)}}',
    );
    out = out.replaceAllMapped(
      RegExp(r'√\s*(?!=\s*)([a-zA-Z0-9]+)'),
      (m) => '\\sqrt{${m.group(1)}}',
    );
    return out;
  }

  /// Score for picking the best duplicate iterate / final line.
  static int stepQualityScore(String latex, String outer) {
    var score = 0;
    if (latex.contains(r'\approx')) score += 40;
    if (RegExp(r'\\sqrt\{\s*' + RegExp.escape(outer) + r'\s*\+').hasMatch(latex)) {
      score += 30;
    }
    if (RegExp(r'\\sqrt\{\s*' + RegExp.escape(outer) + r'\s*\}\s*\+')
        .hasMatch(latex)) {
      score -= 50;
    }
    if (RegExp(r'√\s*=\s*|\\sqrt\{\s*=').hasMatch(latex)) score -= 80;
    if (RegExp(r'[²\^]\s*2|\^\{?2\}?').hasMatch(latex) &&
        !RegExp(r'5\s*/\s*2|5/2').hasMatch(latex)) {
      score += 12;
    }
    if (latex.contains('=')) score += 5;
    if (latex.contains(r'\int') || latex.contains('∫')) score += 10;
    if (latex.contains(r'\int') || latex.contains('∫')) score += 8;
    return score;
  }

  /// Best binomial / simplified iterate line to use when ##SECTION:ans is bad.
  static String? bestFinalIterateLine(
    List<String> rawSteps, {
    required String functionHead,
    required String outerVar,
  }) {
    final escH = RegExp.escape(functionHead);
    final escO = RegExp.escape(outerVar);
    final iterate = RegExp(
      r'^' + escH + r'(?:_\{?\d+\}?)?\(' + escO + r'\)\s*(?:=|\\approx)',
    );

    String? best;
    var bestScore = -0x7fffffff;
    for (final line in rawSteps) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('##')) continue;
      if (!iterate.hasMatch(t)) continue;
      if (isNonMathProse(t)) continue;
      final score = stepQualityScore(t, outerVar);
      if (score > bestScore) {
        bestScore = score;
        best = t;
      }
    }
    return best;
  }

  /// Repair each API math line and synthesize a clean ##SECTION:ans when needed.
  static List<String> normalizeRawSolutionSteps(
    List<String> steps, {
    required EquationInput input,
  }) {
    final notation = VolterraNotation.fromEquationInput(input);
    final repaired = <String>[];
    var currentSection = 'y0';
    for (final line in steps) {
      final t = line.trim();
      final lower = t.toLowerCase();
      if (lower.startsWith('##section:')) {
        currentSection = lower.substring(10).trim();
        repaired.add(line);
        continue;
      }
      if (t.isEmpty || t.startsWith('##')) {
        repaired.add(line);
        continue;
      }
      var math = repairCommonArtifacts(t);
      math = normalizeVolterraStepLine(
        math,
        sectionKey: currentSection,
        notation: notation,
      );
      repaired.add(math.isEmpty ? line : math);
    }
    final chained = repairSquaredLhsExactLines(
      repaired,
      functionHead: input.iterateSymbol,
      outerVar: input.outerVariable,
    );
    return ensureFinalAnswerSection(
      chained,
      input: input,
      notation: notation,
    );
  }

  static List<String> ensureFinalAnswerSection(
    List<String> steps, {
    required EquationInput input,
    VolterraNotation? notation,
  }) {
    final note = notation ?? VolterraNotation.fromEquationInput(input);
    final h = input.iterateSymbol;
    final outer = input.outerVariable;

    final ansLines = <String>[];
    var inAns = false;
    for (final line in steps) {
      final lower = line.trim().toLowerCase();
      if (lower == '##section:ans') {
        inAns = true;
        continue;
      }
      if (inAns && lower.startsWith('##section:')) break;
      if (inAns && line.trim().isNotEmpty) ansLines.add(line.trim());
    }

    final ansJoined = ansLines.join('\n');
    final defective = ansLines.isEmpty ||
        RegExp(r'√\s*=\s*|\\sqrt\{\s*=').hasMatch(ansJoined) ||
        RegExp(r'=\s*=\s*').hasMatch(ansJoined) ||
        RegExp(r'\\int|∫|int_\d').hasMatch(ansJoined) ||
        (input.lhsIsSquaredOnFunction &&
            RegExp(
              r'\(\s*' + RegExp.escape(h) + r'\s*\(\s*' + RegExp.escape(outer),
            ).hasMatch(ansJoined) &&
            ansJoined.contains('^'));

    if (!defective) return steps;

    final source = bestFinalIterateLine(
      steps,
      functionHead: h,
      outerVar: outer,
    );
    if (source == null) return steps;

    var finalLine = normalizeVolterraStepLine(
      source,
      sectionKey: 'ans',
      notation: note,
    );
    finalLine = finalLine.replaceAll(r'\approx', '=');
    finalLine = formatFinalAnswerLine(
      finalLine,
      userLhs: note.lhs,
      functionHead: note.functionHead,
      outerVar: note.outerVar,
      innerVar: note.innerVar,
    );
    finalLine = repairCommonArtifacts(finalLine);

    final out = <String>[];
    var skippingAns = false;
    var insertedAns = false;
    for (final line in steps) {
      final lower = line.trim().toLowerCase();
      if (lower == '##section:ans') {
        if (!insertedAns) {
          out.add('##SECTION:ans');
          out.add('##LABEL:Final Answer');
          out.add(finalLine);
          insertedAns = true;
        }
        skippingAns = true;
        continue;
      }
      if (skippingAns && lower.startsWith('##section:')) {
        skippingAns = false;
      }
      if (skippingAns) continue;
      out.add(line);
    }
    if (!insertedAns) {
      out.addAll(['##SECTION:ans', '##LABEL:Final Answer', finalLine]);
    }
    return out;
  }

  static String? iterateHeadFromLatex(String latex) {
    final m = RegExp(r'^([A-Za-z](?:_\{?\d+\}?)?)\(').firstMatch(latex.trim());
    return m?.group(1);
  }

  /// Standalone ##LABEL-style words (Integrate, Simplify, …) — not equations.
  static bool isBareStepLabel(String s) {
    final t = cleanMathLine(s).trim();
    if (t.isEmpty) return true;
    if (isNonMathProse(t)) return true;
    if (!t.contains('=') &&
        !t.contains('∫') &&
        !t.contains(r'\int') &&
        !t.contains('^') &&
        !t.contains('_') &&
        !t.contains(r'\') &&
        RegExp(r'^[A-Za-z][A-Za-z\s]{0,24}$').hasMatch(t)) {
      return true;
    }
    return false;
  }

  /// Prose / corrupted lines that must not appear in the math board.
  static bool isNonMathProse(String s) {
    final t = s.trim();
    if (t.isEmpty) return true;
    if (t.contains(r'$m.group') || t.contains('m.group(')) return true;
    if (RegExp(r'^##', caseSensitive: false).hasMatch(t)) return true;
    if (RegExp(
      r'^(?:Correction term|Update|Expand|Integrate|Simplify|Substitute|Factor)\s*$',
      caseSensitive: false,
    ).hasMatch(t)) {
      return true;
    }
    if (RegExp(
      r'Final solution for the unknown|Starting trial for VIM|Method:\s*Variational',
      caseSensitive: false,
    ).hasMatch(t)) {
      return true;
    }
    if (RegExp(
      r'for small|Let\s*\(\s*s|but for exactness|keep as:',
      caseSensitive: false,
    ).hasMatch(t)) {
      return true;
    }
    // The VERIFY self-check sentence ("Checked at x=1: both sides agree
    // (≈0.0167)") is narration, not a result — it belongs in the Notes
    // bullet for the line it's verifying, never as its own math row.
    if (t.toLowerCase().contains('both sides agree')) return true;
    return false;
  }

  /// A pure label line like "Bracket =" or "Inside the bracket: sum ="
  /// where the model put the real expression on the *next* raw line —
  /// never valid math by itself. Real math never has a bare run of
  /// letters/spaces/brackets ending in "=" with no digits, parens, or
  /// backslash in it, so this is safe to treat purely as narration.
  static bool isLabelOnlyLine(String s) {
    final t = LatexUtils.clean(s).trim();
    if (t.isEmpty) return false;
    if (RegExp(r'\d').hasMatch(t)) return false;
    if (t.contains('(') || t.contains(')') || t.contains(r'\')) return false;
    if (!RegExp(r'[A-Za-z]').hasMatch(t)) return false;
    return RegExp(r'=\s*$').hasMatch(t);
  }

  static String cleanMathLine(String raw) {
    var s = LatexUtils.clean(raw);
    s = s.replaceFirst(
      RegExp(
        r'^(?:Set up|Substitute|Integrate|Simplify|Verify|Expand|Factorize|Factorise|'
        r'Rearrange|Solve|Differentiate|Evaluate|Final Answer|Initial guess|'
        r'Apply correction|Graph)\s*:?\s*',
        caseSensitive: false,
      ),
      '',
    );
    s = s.replaceFirst(
      RegExp(
        r'^(?:so|thus|hence|now|then|therefore|we|this|next|here)\b[^=∫\\]*',
        caseSensitive: false,
      ),
      '',
    ).trim();
    // Drop any other narrative lead-in word(s) sitting in front of an "="
    // (e.g. "Bracket =", "Inside the bracket: sum =", "Result of integral
    // ="). Genuine math never has a bare run of 4+ letters/spaces right
    // before "=" with no digits/parens/underscore in it, so this is safe —
    // real variable names are short (y, R, dy/dt) or carry subscripts.
    s = s.replaceFirst(
      RegExp(r'^[A-Za-z][A-Za-z\s\[\]:.,]{3,40}?=(?!=)'),
      '= ',
    ).trim();
    // Nothing but the bare "=" survived (the label had no expression after
    // it on this line) — drop it rather than emit a dangling "=".
    if (s == '=') return '';
    return stripTemplateCorruption(s);
  }

  /// Final answer: always **h(outer) \approx …** when the user's equation
  /// used a compound LHS — `\approx`, not `=`, because the displayed answer
  /// is the N-th VIM iterate (a truncated series), not an exact closed
  /// form. Uses the `\approx` LaTeX token (not the raw `≈` glyph) because
  /// that's the token the rest of this file's alignment/repair functions
  /// already recognize (see e.g. _fixMissingEqualsOnIterateLine) — feeding
  /// them a raw `≈` they don't pattern-match for risks them inserting a
  /// second, conflicting operator next to it.
  static String formatFinalAnswerLine(
    String latex, {
    required String userLhs,
    required String functionHead,
    required String outerVar,
    String innerVar = 't',
  }) {
    final cleaned = repairCommonArtifacts(cleanMathLine(latex));
    final converted = repairCommonArtifacts(
      EquationParser.convertAnswerToFunctionForm(
        userLhs: userLhs,
        answerLine: cleaned,
        functionHead: functionHead,
        outerVar: outerVar,
        innerVar: innerVar,
      ),
    );
    return markFinalAnswerApproximate(converted);
  }

  /// Swaps the headline's top-level `=` for `\approx`. Shared by
  /// formatFinalAnswerLine here and sanitizeForMathTex's ans-section path
  /// (the actual on-screen renderer), so both the clipboard/export text and
  /// the live result screen agree on the symbol regardless of which one a
  /// given final-answer line happens to flow through.
  static String markFinalAnswerApproximate(String s) {
    if (s.contains('≈') || s.contains(r'\approx')) return s;
    final eq = s.indexOf('=');
    if (eq < 0) return s;
    if (eq > 0 && '<>!'.contains(s[eq - 1])) return s;
    if (eq + 1 < s.length && s[eq + 1] == '=') return s;
    final left = s.substring(0, eq).trimRight();
    final right = s.substring(eq + 1).trimLeft();
    return '$left \\approx $right';
  }

  static bool shouldRenderAsMath(String s) {
    final t = cleanMathLine(s);
    if (t.isEmpty || isNonMathProse(t)) return false;
    if (RegExp(
      r'^(?:So|Thus|Hence|We|This|Therefore|Next|Here|Now|Then|Substitute|Integrate|Simplify)\b',
      caseSensitive: false,
    ).hasMatch(t) &&
        !t.contains('=') &&
        !t.contains('∫') &&
        !t.contains(r'\int')) {
      return false;
    }
    final letters = RegExp(r'[a-zA-Z]').allMatches(t).length;
    final mathSym = RegExp(r'[0-9=^_{}\\∫\(\)]').allMatches(t).length;
    if (letters > 24 && mathSym < 4) return false;
    if (RegExp(r'^[a-zA-Z\s]{12,}$').hasMatch(t) &&
        !t.contains('=') &&
        !t.contains('^') &&
        !t.contains('∫') &&
        !t.contains(r'\')) {
      return false;
    }
    // Narrative transitions the model sometimes emits between steps (e.g.
    // "term-by-term from 0 to x:", "0→x term-by-term:") slip past every
    // check above on the strength of a single stray digit or letter, and
    // then get rendered as if they were a math line instead of being
    // filtered out as a note. Every genuine math line in this app's output
    // states an equation, an integral, or a super/subscript; once a line
    // has more than one word-length token, require one of those rather
    // than just "contains a qualifying character somewhere".
    final wordTokens = RegExp(r'[a-zA-Z]{2,}').allMatches(t).length;
    final hasEquationOrIntegral =
        t.contains('=') || t.contains('∫') || t.contains(r'\int');
    final hasSuperOrSubscript = RegExp(r'[a-zA-Z0-9\)]\s*[\^_]').hasMatch(t);
    if (wordTokens >= 2 && !hasEquationOrIntegral && !hasSuperOrSubscript) {
      return false;
    }
    return t.contains(RegExp(r'[0-9=y\^_∫\\()]'));
  }

  static String convertSlashesToFrac(String input) =>
      LatexUtils.convertSlashesToFrac(input);
}
