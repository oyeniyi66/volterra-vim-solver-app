import 'volterra_notation.dart';

/// One-line hints shown directly above each equation when Notes is on.
abstract final class StepExplanation {
  static const _subs = '₀₁₂₃₄₅₆₇₈₉';

  static String brief({
    required String label,
    required String sectionKey,
    String? apiNote,
    String latex = '',
    VolterraNotation? notation,
  }) =>
      contextual(
        label: label,
        latex: latex,
        sectionKey: sectionKey,
        apiNote: apiNote,
        notation: notation,
      );

  static String contextual({
    required String label,
    required String latex,
    required String sectionKey,
    String? apiNote,
    VolterraNotation? notation,
  }) {
    if (apiNote != null && apiNote.trim().isNotEmpty) {
      return _clip(_stripBullet(apiNote.trim()));
    }

    final h = notation?.functionHead ?? 'y';
    final outer = notation?.outerVar ?? 'x';
    final inner = notation?.innerVar ?? 't';
    final k = _sectionIndex(sectionKey);
    final prev = (k == null || k <= 0) ? _hk(h, 0) : _hk(h, k - 1);
    final curr = (k != null && k > 0) ? _hk(h, k) : '$h($outer)';
    final L = latex;
    final labelHint = _fromLabel(
      label,
      curr: curr,
      prev: prev,
      sectionKey: sectionKey,
    );
    if (_isSpecificLabel(label)) {
      return labelHint;
    }

    if (_hasLambda(L)) {
      return 'Set up the correction functional with λ.';
    }

    if (_hasIntegral(L) && _hasCorrectionJ(L)) {
      if (notation?.allowCorrectionJ == true) {
        final j = _correctionLabel(L);
        if (k != null && k >= 1) {
          return 'Set up correction integral $j using ${_hk(h, k - 1)}($inner).';
        }
        return 'Set up the correction integral $j($outer).';
      }
      if (k != null && k >= 1) {
        return 'Set up the integral with ${_hk(h, k - 1)}($inner) in the kernel.';
      }
      return 'Set up and evaluate the Volterra integral.';
    }

    if (_hasSquaredIterate(L, h)) {
      if (_hasCorrectionJ(L) && notation?.allowCorrectionJ == true) {
        return k != null && k >= 1
            ? 'Enforce squared iterate for $curr with $prev correction.'
            : 'Form the squared iterate constraint for $curr.';
      }
      if (_hasCorrectionJ(L)) {
        return k != null && k >= 1
            ? 'Enforce squared iterate for $curr after evaluating ∫.'
            : 'Form the squared iterate constraint for $curr.';
      }
      return 'Write the squared iterate equation for $curr.';
    }

    if (_hasSqrt(L) && !_hasIntegral(L)) {
      if (sectionKey == 'y0') {
        return 'Choose initial trial $prev($outer).';
      }
      if (k != null && k >= 1) {
        return 'Solve for the next iterate $curr.';
      }
      return 'Take the square root for $h($outer).';
    }

    if (_hasApprox(L)) {
      return k != null && k >= 1
          ? 'Approximate $curr using binomial expansion in $prev.'
          : 'Leading-order approximation for $h($outer).';
    }

    if (_hasIntegral(L) && !_mentionsIterate(L, h, outer)) {
      if (sectionKey == 'y0') {
        return 'Set up the Volterra integral with ${prev}($inner).';
      }
      return k != null && k >= 1
          ? 'Evaluate ∫ with $prev($inner) substituted.'
          : 'Evaluate the integral term.';
    }

    if (sectionKey == 'ans') {
      return 'Final solution for $h($outer).';
    }
    if (sectionKey == 'y0') {
      if (_hasSqrt(L) || _hasIntegral(L)) {
        return 'Choose initial trial ${prev}($outer).';
      }
      return 'Initial approximation for VIM.';
    }

    return labelHint;
  }

  static bool _isSpecificLabel(String label) {
    final key = label.toLowerCase();
    const keys = [
      'simplify',
      'expand',
      'factor',
      'substitute',
      'rearrange',
      'differentiate',
      'graph',
    ];
    return keys.any(key.contains);
  }

  static String _correctionLabel(String latex) {
    final m = RegExp(r'J_\{?(\d+)\}?', caseSensitive: false).firstMatch(latex);
    if (m == null) return 'J';
    final d = int.parse(m.group(1)!);
    final sub = d < _subs.length ? _subs[d] : d.toString();
    return 'J$sub';
  }

  static String _fromLabel(
    String label, {
    required String curr,
    required String prev,
    required String sectionKey,
  }) {
    final key = label.toLowerCase();

    if (key.contains('initial') || key.contains('guess')) {
      return 'Initial trial $prev.';
    }
    if (key.contains('substitute')) {
      return sectionKey == 'y0'
          ? 'Substitute the trial into the operator.'
          : 'Substitute $prev into the kernel.';
    }
    if (key.contains('integrate')) return 'Evaluate the integral term.';
    if (key.contains('simplify')) return 'Simplify using $prev.';
    if (key.contains('expand')) return 'Expand products or powers.';
    if (key.contains('factor')) return 'Factor common terms.';
    if (key.contains('rearrange')) return 'Rearrange for $curr.';
    if (key.contains('solve')) return 'Solve for the next iterate $curr.';
    if (key.contains('differentiate')) return 'Differentiate as needed.';
    if (key.contains('correction')) return 'Apply the VIM correction step.';
    if (key.contains('graph')) return 'Check the solution form.';

    if (label.trim().isEmpty) return 'VIM step for $curr.';
    return '${label.trim()[0].toUpperCase()}${label.trim().substring(1)} for $curr.';
  }

  static int? _sectionIndex(String sectionKey) {
    if (sectionKey == 'y0') return 0;
    if (sectionKey == 'ans') return null;
    final m = RegExp(r'^y(\d+)$').firstMatch(sectionKey);
    return m != null ? int.parse(m.group(1)!) : null;
  }

  static String _hk(String h, int k) {
    if (k < 0) return '$h($k)';
    final sub = k < _subs.length ? _subs[k] : k.toString();
    return '$h$sub';
  }

  static bool _hasIntegral(String s) =>
      s.contains(r'\int') || s.contains('∫');

  static bool _hasCorrectionJ(String s) =>
      RegExp(r'J_\{?\d+', caseSensitive: false).hasMatch(s);

  static bool _hasSqrt(String s) => s.contains(r'\sqrt') || s.contains('√');

  static bool _hasApprox(String s) =>
      s.contains(r'\approx') || s.contains('≈');

  static bool _hasLambda(String s) =>
      s.contains(r'\lambda') || s.contains('λ');

  static bool _mentionsIterate(String s, String h, String outer) {
    final esc = RegExp.escape(h);
    final escO = RegExp.escape(outer);
    return RegExp(
      esc + r'_\{?\d+\}?\s*\(' + escO + r'\)|\(\s*' + esc + r'_\{?\d+\}?\s*\(',
      caseSensitive: false,
    ).hasMatch(s);
  }

  static bool _hasSquaredIterate(String s, String h) {
    final esc = RegExp.escape(h);
    return RegExp(
      r'\(\s*' + esc + r'_?\{?\d+\}?\s*\([^)]*\)\s*\)\s*(\^|\^\{)\s*2',
      caseSensitive: false,
    ).hasMatch(s);
  }

  static String _stripBullet(String s) {
    var t = s.trimLeft();
    while (t.startsWith('•') || t.startsWith('·') || t.startsWith('-')) {
      t = t.substring(1).trimLeft();
    }
    return t;
  }

  static String _clip(String s) => s.length > 120 ? '${s.substring(0, 117)}…' : s;
}
