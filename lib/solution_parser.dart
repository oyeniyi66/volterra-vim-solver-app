import 'equation_utils.dart';
import 'solution_math.dart';
import 'step_explanation.dart';
import 'volterra_notation.dart';

class SolutionStep {
  final String label;
  final String latex;
  final String? apiNote;

  const SolutionStep({
    required this.label,
    required this.latex,
    this.apiNote,
  });
}

class SolutionSection {
  final String sectionKey;
  final List<SolutionStep> steps;

  const SolutionSection({required this.sectionKey, required this.steps});

  static String _subscript(int n) {
    const subs = '₀₁₂₃₄₅₆₇₈₉';
    if (n >= 0 && n < subs.length) return subs[n];
    return n.toString();
  }

  /// Section header — always tied to [sectionKey] (y₁, y₂, …), not inferred from step text.
  String titleFor({
    VolterraNotation? notation,
    String outerVar = 'x',
  }) {
    if (notation != null) {
      return _titleWithNotation(notation);
    }
    if (sectionKey == 'ans') return 'Final answer';
    if (sectionKey == 'y0') return 'Initial approximation';

    final m = RegExp(r'^y(\d+)$').firstMatch(sectionKey);
    if (m != null) {
      final k = int.parse(m.group(1)!);
      if (k >= 1) {
        return 'Iteration  y${_subscript(k)}($outerVar)';
      }
    }
    return sectionKey;
  }

  String get title => titleFor();

  String _titleWithNotation(VolterraNotation n) {
    if (sectionKey == 'ans') return 'Final answer';
    if (sectionKey == 'y0') return 'Initial approximation';

    final h = n.functionHead;
    final outer = n.outerVar;
    final m = RegExp(r'^y(\d+)$').firstMatch(sectionKey);
    if (m != null) {
      final k = int.parse(m.group(1)!);
      if (k >= 1) {
        final arg = outer.length == 1 ? outer.toLowerCase() : outer;
        return 'Iteration  ${_iterateSubscript(h, k)}($arg)';
      }
    }
    return sectionKey;
  }

  static String _iterateSubscript(String head, int k) {
    return '$head${_subscript(k)}';
  }

  bool get isFinal => sectionKey == 'ans';
}

/// Splits embedded newlines (older history entries stored one blob per line).
List<String> expandRawSolutionLines(List<String> raw) {
  final out = <String>[];
  for (final line in raw) {
    final parts = line.split(RegExp(r'\r?\n'));
    if (parts.length == 1) {
      out.add(line);
    } else {
      out.addAll(parts);
    }
  }
  return out;
}

List<SolutionSection> parseSolutionSections(
  List<String> raw, {
  String? unknownArgument,
  VolterraNotation? notation,
}) {
  raw = expandRawSolutionLines(raw);
  final sections = <SolutionSection>[];
  String? currentSection;
  String? pendingLabel;
  String? pendingNote;
  final steps = <SolutionStep>[];
  var indexInSection = 0;

  void flush() {
    if (currentSection != null && steps.isNotEmpty) {
      final refined = _refineSectionSteps(
        sectionKey: currentSection,
        steps: steps,
        notation: notation,
      );
      if (refined.isNotEmpty) {
        sections.add(SolutionSection(
          sectionKey: currentSection,
          steps: refined,
        ));
      }
    }
  }

  void addMath(String line, {String? label}) {
    var cleaned = SolutionMath.cleanMathLine(line);
    cleaned = SolutionMath.normalizeVolterraStepLine(
      cleaned,
      sectionKey: currentSection ?? 'ans',
      notation: notation,
    );
    if (cleaned.isEmpty || !SolutionMath.shouldRenderAsMath(cleaned)) return;

    if (currentSection == 'ans' && notation != null) {
      cleaned = SolutionMath.formatFinalAnswerLine(
        cleaned,
        userLhs: notation.lhs,
        functionHead: notation.functionHead,
        outerVar: notation.outerVar,
        innerVar: notation.innerVar,
      );
    }

    // Continuation line "= …" → attach to previous step for one neat chain.
    if (RegExp(r'^\s*=').hasMatch(cleaned) && steps.isNotEmpty) {
      final prev = steps.removeLast();
      steps.add(SolutionStep(
        label: prev.label,
        latex: '${prev.latex} $cleaned',
        apiNote: prev.apiNote ?? pendingNote,
      ));
      pendingLabel = null;
      pendingNote = null;
      return;
    }

    steps.add(SolutionStep(
      label: SolutionMath.inferLabel(
        apiLabel: label,
        sectionKey: currentSection ?? 'ans',
        stepIndexInSection: indexInSection,
      ),
      latex: cleaned,
      apiNote: pendingNote,
    ));
    indexInSection++;
    pendingLabel = null;
    pendingNote = null;
  }

  for (final line in raw) {
    final t = line.trim();
    if (t.isEmpty) continue;

    if (t.startsWith('##SECTION:')) {
      flush();
      steps.clear();
      indexInSection = 0;
      currentSection = t.substring(10).trim().toLowerCase();
      pendingLabel = null;
      pendingNote = null;
    } else if (t.startsWith('##LABEL:')) {
      pendingLabel = t.substring(8).trim();
      continue;
    } else if (t.startsWith('##NOTE:')) {
      pendingNote = t.substring(7).trim();
      continue;
    } else if (t.startsWith('##')) {
      continue;
    } else if (SolutionMath.isLabelOnlyLine(t)) {
      // "Bracket =" / "Inside the bracket: sum =" — the real expression is
      // on the next raw line. Keep the label as the note for that line
      // instead of letting it render as a bare math row.
      pendingNote = t.replaceFirst(RegExp(r'\s*=\s*$'), '').trim();
      continue;
    } else if (t.toLowerCase().contains('both sides agree')) {
      // VERIFY self-check sentence — narration, not a result row.
      pendingNote = t;
      continue;
    } else {
      final clean = SolutionMath.cleanMathLine(t);
      if (clean.isEmpty) continue;
      if (SolutionMath.shouldRenderAsMath(clean)) {
        if (currentSection == null && steps.isEmpty) {
          currentSection = 'y0';
        }
        addMath(t, label: pendingLabel);
      } else if (clean.length > 8 && !clean.startsWith('##')) {
        // Narrative only — attach as note, never put in the math box.
        pendingNote = clean;
      }
    }
  }
  flush();

  if (sections.isEmpty) {
    currentSection = 'ans';
    for (final line in raw) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('##')) continue;
      if (SolutionMath.shouldRenderAsMath(LatexUtils.clean(t))) addMath(t);
    }
    flush();
  }

  sections.sort(
    (a, b) => _sectionSortIndex(a.sectionKey)
        .compareTo(_sectionSortIndex(b.sectionKey)),
  );

  return sections;
}

int _sectionSortIndex(String key) {
  if (key == 'y0') return 0;
  final m = RegExp(r'^y(\d+)$').firstMatch(key);
  if (m != null) return int.parse(m.group(1)!);
  if (key == 'ans') return 1000;
  return 500;
}

/// Distinct ##SECTION:y1…yN markers in raw API lines.
int countRawIterationSections(List<String> raw) {
  final keys = <int>{};
  for (final line in raw) {
    final m = RegExp(r'^##SECTION:y(\d+)$', caseSensitive: false)
        .firstMatch(line.trim());
    if (m != null) {
      final k = int.parse(m.group(1)!);
      if (k >= 1) keys.add(k);
    }
  }
  return keys.length;
}

/// Merges API chunks by ##SECTION key — later chunks replace earlier ones (no duplication).
List<String> mergeSolutionRawSteps(List<String> base, List<String> extra) {
  final sections = <String, List<String>>{};

  void ingest(List<String> lines) {
    String? key;
    for (final line in lines) {
      final t = line.trim();
      if (t.isEmpty) continue;
      final lower = t.toLowerCase();
      if (lower.startsWith('##section:')) {
        key = lower.substring('##section:'.length);
        sections[key] = [t];
      } else if (key != null) {
        sections[key]!.add(line);
      }
    }
  }

  ingest(base);
  ingest(extra);

  final orderedKeys = sections.keys.toList()
    ..sort((a, b) => _sectionSortIndex(a).compareTo(_sectionSortIndex(b)));

  final out = <String>[];
  for (final key in orderedKeys) {
    out.addAll(sections[key]!);
  }
  return out;
}

/// How many ##SECTION:y1…yN blocks appear in parsed sections (excludes y0).
int countDeliveredIterations(List<SolutionSection> sections) {
  var n = 0;
  for (final s in sections) {
    final m = RegExp(r'^y(\d+)$').firstMatch(s.sectionKey);
    if (m != null && int.parse(m.group(1)!) >= 1) n++;
  }
  return n;
}

List<SolutionStep> _refineSectionSteps({
  required String sectionKey,
  required List<SolutionStep> steps,
  VolterraNotation? notation,
}) {
  if (steps.isEmpty) return steps;
  final outer = notation?.outerVar ?? 'x';

  final normalized = <SolutionStep>[];
  for (final st in steps) {
    final latex = SolutionMath.normalizeVolterraStepLine(
      st.latex,
      sectionKey: sectionKey,
      notation: notation,
    );
    if (latex.isEmpty || !SolutionMath.shouldRenderAsMath(latex)) continue;
    normalized.add(SolutionStep(
      label: st.label,
      latex: latex,
      apiNote: st.apiNote,
    ));
  }
  if (normalized.isEmpty) return steps;

  if (sectionKey == 'ans') {
    final h = notation?.functionHead ?? 'u';
    return _refineFinalAnswerSteps(
      normalized,
      h,
      outer,
      RegExp.escape(h),
      RegExp.escape(outer),
      notation,
    );
  }

  // Keep full step-by-step work; drop only exact duplicate math lines.
  return _dedupeStepsPreservingOrder(normalized, outer);
}

String _stepDedupeKey(String latex) =>
    latex.replaceAll(RegExp(r'\s+'), '').toLowerCase();

List<SolutionStep> _dedupeStepsPreservingOrder(
  List<SolutionStep> steps,
  String outer,
) {
  final seen = <String>{};
  final out = <SolutionStep>[];
  for (final st in steps) {
    final key = _stepDedupeKey(st.latex);
    if (key.isEmpty) continue;
    if (!seen.add(key)) continue;
    out.add(st);
  }
  return out;
}

List<SolutionStep> _refineFinalAnswerSteps(
  List<SolutionStep> steps,
  String h,
  String outer,
  String escH,
  String escO,
  VolterraNotation? notation,
) {
  final headline = RegExp('^$escH\\(' + escO + r'\)\s*(?:=|\\approx)');
  final work = <SolutionStep>[];
  SolutionStep? bestHeadline;

  for (final st in steps) {
    final l = st.latex;
    if (!headline.hasMatch(l)) {
      work.add(st);
      continue;
    }
    if (RegExp(r'\\sqrt\{\s*' + escO + r'\s*\}\s*\+\\frac\{4\}\{15\}')
        .hasMatch(l)) {
      continue;
    }
    if (bestHeadline == null ||
        SolutionMath.stepQualityScore(l, outer) >
            SolutionMath.stepQualityScore(bestHeadline.latex, outer)) {
      bestHeadline = st;
    }
  }

  if (bestHeadline == null) {
    return _dedupeStepsPreservingOrder(steps, outer);
  }

  var latex = bestHeadline.latex.replaceAll(r'\approx', '=');
  if (notation != null) {
    latex = SolutionMath.formatFinalAnswerLine(
      latex,
      userLhs: notation.lhs,
      functionHead: notation.functionHead,
      outerVar: notation.outerVar,
      innerVar: notation.innerVar,
    );
  }
  final headlineStep = SolutionStep(
    label: bestHeadline.label,
    latex: latex,
    apiNote: bestHeadline.apiNote,
  );

  final merged = [...work, headlineStep];
  return _dedupeStepsPreservingOrder(merged, outer);
}

/// Keeps y0, y1…y[requested], and ans; drops higher iteration sections.
List<SolutionSection> trimSectionsToIterationCount(
  List<SolutionSection> sections,
  int requestedIterations,
) {
  final maxK = requestedIterations.clamp(
    EquationInput.minIterations,
    EquationInput.maxIterations,
  );
  return sections.where((s) {
    if (s.sectionKey == 'ans' || s.sectionKey == 'y0') return true;
    final m = RegExp(r'^y(\d+)$').firstMatch(s.sectionKey);
    if (m == null) return false;
    return int.parse(m.group(1)!) <= maxK;
  }).toList();
}

String buildSolutionClipboardText({
  required List<SolutionSection> sections,
  required String equation,
  bool includeNotes = false,
  VolterraNotation? notation,
}) {
  final b = StringBuffer();
  b.writeln('Volterra VIM — Solution');
  b.writeln('─' * 32);
  if (equation.isNotEmpty) {
    b.writeln('Equation: $equation\n');
  }
  final outerVar = notation?.outerVar ?? 'x';
  for (final sec in sections) {
    b.writeln(
      sec.titleFor(notation: notation, outerVar: outerVar).toUpperCase(),
    );
    for (final st in sec.steps) {
      if (SolutionMath.isBareStepLabel(st.latex)) continue;
      if (includeNotes) {
        final note = StepExplanation.contextual(
          label: st.label,
          latex: st.latex,
          sectionKey: sec.sectionKey,
          apiNote: st.apiNote,
          notation: notation,
        );
        if (note.trim().isNotEmpty) {
          b.writeln('• $note');
        }
      }
      final rendered = SolutionMath.sanitizeForMathTex(
        st.latex,
        notation: notation,
        sectionKey: sec.sectionKey,
      );
      final chain = SolutionMath.splitEquationChain(
        rendered.isNotEmpty ? rendered : st.latex,
      );
      if (chain.isEmpty) {
        b.writeln(SolutionMath.toReadablePlain(st.latex));
      } else {
        for (final line in chain) {
          b.writeln(SolutionMath.toReadablePlain(line));
        }
      }
      b.writeln();
    }
  }
  b.writeln('Method: Variational Iteration Method');
  return b.toString();
}

/// Expected iterate index from section key (`y2` → 2).
int? iterateIndexFromSectionKey(String sectionKey) {
  if (sectionKey == 'y0') return 0;
  final m = RegExp(r'^y(\d+)$').firstMatch(sectionKey);
  return m != null ? int.tryParse(m.group(1)!) : null;
}

/// True when [line] is a valid simplified iterate result for [sectionKey].
bool isValidIterateResultLine(
  String line,
  EquationInput input, {
  required String sectionKey,
}) {
  final t = line.trim();
  if (t.isEmpty || t.startsWith('##')) return false;
  if (RegExp(r'\\int|∫').hasMatch(t)) return false;

  final h = RegExp.escape(input.iterateSymbol);
  final outer = input.outerVariable;
  final inner = input.integrationArgument;
  final idx = iterateIndexFromSectionKey(sectionKey);

  final m = RegExp(
    h + r'_\{?(\d+)\}?\(' + RegExp.escape(outer) + r'\)\s*=\s*(.+)',
    caseSensitive: false,
  ).firstMatch(t);
  if (m == null) return false;

  final sub = int.tryParse(m.group(1)!);
  if (idx != null && sub != null && sub != idx) return false;

  final rhs = m.group(2)!.trim();
  if (rhs.isEmpty) return false;

  // Common model error: y_k(x) = t (inner variable on RHS).
  if (outer != inner &&
      RegExp(r'^' + RegExp.escape(inner) + r'$').hasMatch(rhs)) {
    return false;
  }

  // After y0, iterate must be an expression in the outer variable (not bare inner).
  if (idx != null && idx >= 1 && outer != inner) {
    final hasOuter = RegExp(
      RegExp.escape(outer) + r'(?![a-zA-Z0-9_])',
    ).hasMatch(rhs);
    final isZero = RegExp(r'^0$').hasMatch(rhs);
    if (!hasOuter && !isZero) return false;
  }

  return true;
}

/// Rewrite `y_k(x) = expr` → `y_k(t) = expr` with [outer] → [inner] for ∫ substitution.
String? iterateForInnerVariable(String resultLine, EquationInput input) {
  final outer = input.outerVariable;
  final inner = input.integrationArgument;
  if (outer == inner) return null;

  final h = RegExp.escape(input.iterateSymbol);
  final m = RegExp(
    '(' + h + r'_\{?\d+\}?\()' + RegExp.escape(outer) + r'(\)\s*=\s*)(.+)',
    caseSensitive: false,
  ).firstMatch(resultLine.trim());
  if (m == null) return null;

  final lhs = '${m.group(1)}$inner${m.group(2)}';
  final expr = m.group(3)!;
  final innerExpr = expr.replaceAllMapped(
    RegExp(RegExp.escape(outer) + r'(?![a-zA-Z0-9_])'),
    (_) => inner,
  );
  return '$lhs$innerExpr';
}

/// Last simplified iterate line (no ∫) — use for substitution in the next step.
String? iterateResultLine(
  List<String> raw,
  String sectionKey,
  EquationInput input,
) {
  final snippet = sectionSnippet(raw, sectionKey);
  if (snippet == null) return null;

  final lines = snippet.split('\n');
  String? afterResultLabel;

  for (var i = 0; i < lines.length; i++) {
    final t = lines[i].trim();
    if (t.toLowerCase().startsWith('##label:result')) {
      for (var j = i + 1; j < lines.length; j++) {
        final candidate = lines[j].trim();
        if (candidate.isEmpty || candidate.startsWith('##')) continue;
        if (isValidIterateResultLine(candidate, input, sectionKey: sectionKey)) {
          afterResultLabel = candidate;
        }
        break;
      }
    }
  }
  if (afterResultLabel != null) return afterResultLabel;

  for (var i = lines.length - 1; i >= 0; i--) {
    final t = lines[i].trim();
    if (isValidIterateResultLine(t, input, sectionKey: sectionKey)) {
      return t;
    }
  }
  return null;
}

/// Context passed to the next VIM step — result line + binomial approx if needed.
String? iterateContextForNextStep(
  List<String> raw,
  String sectionKey,
  EquationInput input,
) {
  final snippet = sectionSnippet(raw, sectionKey);
  if (snippet == null) return null;

  final buf = StringBuffer();
  final result = iterateResultLine(raw, sectionKey, input);
  if (result != null) {
    buf.writeln('PRIOR ITERATE RESULT (copy coefficients exactly):');
    buf.writeln(result);
    final innerForm = iterateForInnerVariable(result, input);
    if (innerForm != null) {
      buf
        ..writeln()
        ..writeln(
          'INSIDE ∫ substitute (replace ${input.outerVariable} → ${input.integrationArgument}):',
        )
        ..writeln(innerForm);
    }
  }

  if (input.lhsIsSquaredOnFunction) {
    for (final line in snippet.split('\n')) {
      final t = line.trim();
      if (t.contains('≈') || t.contains(r'\approx')) {
        buf.writeln(t);
      }
    }
  }

  final compact = buf.toString().trim();
  return compact.isEmpty ? snippet : compact;
}

/// Build ##SECTION:ans from the last iterate result line (deterministic alignment).
List<String> buildAnsLinesFromIterateResult(
  EquationInput input,
  String lastResultLine,
) {
  final h = input.iterateSymbol;
  final outer = input.outerVariable;
  final solLhs = input.iterateLhs;

  final m = RegExp(
    RegExp.escape(h) +
        r'_\{?\d+\}?\(' +
        RegExp.escape(outer) +
        r'\)\s*=\s*(.+)',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(lastResultLine.trim());

  final rhs = (m?.group(1) ?? lastResultLine).trim().split('\n').first.trim();
  final ansLine = input.lhsIsSquaredOnFunction
      ? '${h}($outer) ≈ $rhs'
      : '$solLhs = $rhs';

  return [
    '##SECTION:ans',
    '##LABEL:Final Answer',
    ansLine,
  ];
}

/// Lines belonging to one ##SECTION:yk block (for continuation prompts).
String? sectionSnippet(List<String> raw, String sectionKey) {
  final buf = StringBuffer();
  var inSection = false;
  final header = '##section:${sectionKey.toLowerCase()}';
  for (final line in raw) {
    final t = line.trim();
    final lower = t.toLowerCase();
    if (lower == header) {
      inSection = true;
      continue;
    }
    if (inSection && lower.startsWith('##section:')) break;
    if (inSection && t.isNotEmpty) {
      if (buf.length > 5000) break;
      buf.writeln(line);
    }
  }
  final s = buf.toString().trim();
  return s.isEmpty ? null : s;
}

bool rawHasIterationSection(List<String> raw, int k) {
  final key = '##section:y$k';
  return raw.any((l) => l.trim().toLowerCase() == key);
}

/// Highest ##SECTION:yK index present in raw steps (0 if none).
int highestDeliveredIterateIndex(List<String> raw) {
  var maxK = 0;
  for (final line in raw) {
    final m = RegExp(r'^##SECTION:y(\d+)$', caseSensitive: false)
        .firstMatch(line.trim());
    if (m != null) {
      final k = int.parse(m.group(1)!);
      if (k > maxK) maxK = k;
    }
  }
  return maxK;
}
