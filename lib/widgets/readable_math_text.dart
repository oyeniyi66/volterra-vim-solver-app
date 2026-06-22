import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:google_fonts/google_fonts.dart';

import '../equation_utils.dart';
import '../solution_math.dart';
import '../volterra_notation.dart';

/// Typeset math for the UI — renders like textbook/LaTeX output (∫ limits,
/// stacked fractions, superscripts). Users never see raw `\frac` / `\int` text.
class ReadableMathText extends StatelessWidget {
  final String source;
  final double fontSize;
  final TextAlign align;
  final Color? color;
  final int? maxLines;
  final FontWeight fontWeight;
  final bool isFieldHint;
  final VolterraNotation? notation;
  final String? sectionKey;
  final MathStyle mathStyle;

  const ReadableMathText({
    super.key,
    required this.source,
    this.fontSize = 16,
    this.align = TextAlign.left,
    this.color,
    this.maxLines,
    this.fontWeight = FontWeight.w400,
    this.isFieldHint = false,
    this.notation,
    this.sectionKey,
    this.mathStyle = MathStyle.display,
  });

  /// Plain-text fallback for copy/export only — not used for on-screen display.
  static String toReadable(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    if (t.startsWith('##')) return t;
    return LatexUtils.snippetToReadable(
      SolutionMath.repairCommonArtifacts(t),
    );
  }

  static String prepareFieldHint(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    if (!t.contains(',')) return toReadable(t);
    return t
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map(toReadable)
        .join(', ');
  }

  static String toRenderTex(
    String raw, {
    VolterraNotation? notation,
    String? sectionKey,
  }) {
    final t = SolutionMath.repairCommonArtifacts(raw.trim());
    if (t.isEmpty) return '';

    if (notation != null || (sectionKey != null && sectionKey!.isNotEmpty)) {
      final sanitized = SolutionMath.sanitizeForMathTex(
        t,
        notation: notation,
        sectionKey: sectionKey,
      );
      if (sanitized.isNotEmpty) return sanitized;
    }

    final attempts = SolutionMath.mathRenderAttempts(t);
    return attempts.isNotEmpty ? attempts.first : '';
  }

  static List<String> renderAttempts(
    String raw, {
    VolterraNotation? notation,
    String? sectionKey,
  }) {
    final t = SolutionMath.repairCommonArtifacts(raw.trim());
    if (t.isEmpty) return const [];

    if (notation != null || (sectionKey != null && sectionKey!.isNotEmpty)) {
      final sanitized = SolutionMath.sanitizeForMathTex(
        t,
        notation: notation,
        sectionKey: sectionKey,
      );
      if (sanitized.isNotEmpty) {
        return SolutionMath.mathRenderAttempts(sanitized);
      }
    }

    return SolutionMath.mathRenderAttempts(t);
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;

    if (isFieldHint) {
      return _FieldHintRow(source: source, fontSize: fontSize, color: c);
    }

    final attempts = renderAttempts(
      source,
      notation: notation,
      sectionKey: sectionKey,
    );
    if (attempts.isEmpty) {
      return _plainFallback(source, fontSize, c);
    }

    return _TypesetAttempt(
      attempts: attempts,
      index: 0,
      fontSize: fontSize,
      color: c,
      align: align,
      mathStyle: mathStyle,
      fallbackSource: source,
    );
  }

  Widget _plainFallback(String raw, double fontSize, Color color) {
    final text = toReadable(raw);
    if (text.isEmpty) return const SizedBox.shrink();
    return SelectableText(
      text,
      style: GoogleFonts.inter(
        fontSize: fontSize * 0.92,
        color: color.withValues(alpha: 0.88),
        height: 1.35,
        fontWeight: fontWeight,
      ),
      textAlign: align,
      maxLines: maxLines,
    );
  }
}

class _FieldHintRow extends StatelessWidget {
  final String source;
  final double fontSize;
  final Color color;

  const _FieldHintRow({
    required this.source,
    required this.fontSize,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final parts = source
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return const SizedBox.shrink();

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        for (final part in parts)
          Opacity(
            opacity: 0.62,
            child: ReadableMathText(
              source: part,
              fontSize: fontSize,
              color: color,
              mathStyle: MathStyle.text,
            ),
          ),
      ],
    );
  }
}

class _TypesetAttempt extends StatelessWidget {
  final List<String> attempts;
  final int index;
  final double fontSize;
  final Color color;
  final TextAlign align;
  final MathStyle mathStyle;
  final String fallbackSource;

  const _TypesetAttempt({
    required this.attempts,
    required this.index,
    required this.fontSize,
    required this.color,
    required this.align,
    required this.mathStyle,
    required this.fallbackSource,
  });

  @override
  Widget build(BuildContext context) {
    if (index >= attempts.length) {
      final plain = ReadableMathText.toReadable(fallbackSource);
      if (plain.isEmpty) return const SizedBox.shrink();
      return Text(
        plain,
        style: GoogleFonts.inter(
          fontSize: fontSize * 0.92,
          color: color.withValues(alpha: 0.88),
          height: 1.35,
        ),
        textAlign: align,
      );
    }

    final tex = attempts[index];
    final style = GoogleFonts.inter(
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      color: color.withValues(alpha: 0.92),
      height: 1.2,
      letterSpacing: 0.1,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Math.tex(
        tex,
        textStyle: style,
        mathStyle: mathStyle,
        onErrorFallback: (_) => _TypesetAttempt(
          attempts: attempts,
          index: index + 1,
          fontSize: fontSize,
          color: color,
          align: align,
          mathStyle: mathStyle,
          fallbackSource: fallbackSource,
        ),
      ),
    );
  }
}
