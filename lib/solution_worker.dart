import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'equation_utils.dart';
import 'openai_service.dart';
import 'solution_math.dart';
import 'solution_parser.dart';
import 'step_explanation.dart';
import 'theme/solution_typography.dart';
import 'volterra_notation.dart';

/// Payload for background result preparation (sendable across isolates).
class SolutionPrepareRequest {
  final List<String> rawSteps;
  final Map<String, dynamic>? equationInputMap;
  final int requestedIterations;
  final bool isFromHistory;

  const SolutionPrepareRequest({
    required this.rawSteps,
    this.equationInputMap,
    required this.requestedIterations,
    this.isFromHistory = false,
  });
}

/// One readable equation line in a step block.
class PreparedBoardLine {
  final String text;
  final double leftPad;
  final double widthEstimate;

  const PreparedBoardLine({
    required this.text,
    required this.leftPad,
    required this.widthEstimate,
  });
}

class PreparedBoardStep {
  final String stepKey;
  final String noteText;
  final List<PreparedBoardLine> lines;

  const PreparedBoardStep({
    required this.stepKey,
    required this.noteText,
    required this.lines,
  });
}

class PreparedSectionBoard {
  final List<PreparedBoardStep> steps;
  final double longestLineRight;

  const PreparedSectionBoard({
    required this.steps,
    this.longestLineRight = 12,
  });

  static const empty = PreparedSectionBoard(steps: []);
}

class PreparedResultScreen {
  final List<SolutionSection> sections;
  final Map<String, PreparedSectionBoard> boardStepsBySection;

  const PreparedResultScreen({
    required this.sections,
    required this.boardStepsBySection,
  });
}

class NormalizeStepsRequest {
  final List<String> steps;
  final Map<String, dynamic> equationInputMap;

  const NormalizeStepsRequest({
    required this.steps,
    required this.equationInputMap,
  });
}

abstract final class SolutionWorker {
  @visibleForTesting
  static bool debugRunOnMainIsolate = false;

  static Future<T> _runInBackground<T, A>(T Function(A) callback, A message) {
    if (debugRunOnMainIsolate) {
      return Future<T>(() => callback(message));
    }
    return compute(callback, message);
  }

  static Future<List<String>> parseVimResponse(String content) {
    return _runInBackground(OpenAIService.parseVimResponseInIsolate, content);
  }

  static Future<List<String>> normalizeSolutionSteps({
    required List<String> steps,
    required EquationInput input,
  }) {
    return _runInBackground(
      _normalizeStepsIsolate,
      NormalizeStepsRequest(
        steps: steps,
        equationInputMap: input.toMap(),
      ),
    );
  }

  static Future<PreparedResultScreen> prepareResultScreen({
    required List<String> rawSteps,
    EquationInput? equationInput,
    required int requestedIterations,
    bool isFromHistory = false,
  }) {
    return _runInBackground(
      _prepareResultScreenIsolate,
      SolutionPrepareRequest(
        rawSteps: rawSteps,
        equationInputMap: equationInput?.toMap(),
        requestedIterations: requestedIterations,
        isFromHistory: isFromHistory,
      ),
    );
  }
}

List<String> _normalizeStepsIsolate(NormalizeStepsRequest req) {
  final input = EquationInput.fromMap(req.equationInputMap);
  return SolutionMath.normalizeRawSolutionSteps(req.steps, input: input);
}

PreparedResultScreen _prepareResultScreenIsolate(SolutionPrepareRequest req) {
  final input = req.equationInputMap != null
      ? EquationInput.fromMap(req.equationInputMap!)
      : null;
  final notation = input != null
      ? VolterraNotation.fromEquationInput(input)
      : null;

  final rawLines = expandRawSolutionLines(req.rawSteps);
  final parsed = parseSolutionSections(
    rawLines,
    unknownArgument: input?.outerVariable,
    notation: notation,
  );
  final delivered = countDeliveredIterations(parsed);
  final baseRequested = input?.effectiveIterations ?? req.requestedIterations;
  final requested = req.isFromHistory
      ? math.max(delivered, baseRequested)
      : baseRequested;
  final sections = trimSectionsToIterationCount(parsed, requested);

  final boardStepsBySection = <String, PreparedSectionBoard>{};
  for (final section in sections) {
    final steps = _buildBoardSteps(section: section, notation: notation);
    final fontSize = section.isFinal
        ? SolutionTypography.finalStepMath
        : SolutionTypography.stepMath;
    boardStepsBySection[section.sectionKey] = PreparedSectionBoard(
      steps: steps,
      longestLineRight: _computeLongestLineRight(steps, fontSize),
    );
  }

  return PreparedResultScreen(
    sections: sections,
    boardStepsBySection: boardStepsBySection,
  );
}

List<PreparedBoardStep> _buildBoardSteps({
  required SolutionSection section,
  VolterraNotation? notation,
}) {
  const equationStart = 12.0;
  const continuationIndent = 20.0;
  final lineFontSize = section.isFinal
      ? SolutionTypography.finalStepMath
      : SolutionTypography.stepMath;

  final boardSteps = <PreparedBoardStep>[];

  for (final step in section.steps) {
    if (SolutionMath.isBareStepLabel(step.latex)) continue;

    var displayRaw = step.latex.trim();
    if (section.sectionKey == 'ans' && notation != null) {
      displayRaw = SolutionMath.formatFinalAnswerLine(
        displayRaw,
        userLhs: notation.lhs,
        functionHead: notation.functionHead,
        outerVar: notation.outerVar,
        innerVar: notation.innerVar,
      );
    }

    final mathLines = _mathLinesForStep(displayRaw);
    final lines = <PreparedBoardLine>[];

    for (var j = 0; j < mathLines.length; j++) {
      final text = mathLines[j];
      if (text.isEmpty) continue;
      final left = equationStart +
          (j > 0 && text.trimLeft().startsWith('=') ? continuationIndent : 0);
      lines.add(
        PreparedBoardLine(
          text: text,
          leftPad: left,
          widthEstimate: _estimateTextWidth(text, lineFontSize),
        ),
      );
    }

    if (lines.isEmpty) continue;

    final noteText = StepExplanation.contextual(
      label: step.label,
      latex: step.latex,
      sectionKey: section.sectionKey,
      apiNote: step.apiNote,
      notation: notation,
    );

    boardSteps.add(
      PreparedBoardStep(
        stepKey: '${section.sectionKey}_${step.latex.hashCode}',
        noteText: noteText,
        lines: lines,
      ),
    );
  }

  return boardSteps;
}

List<String> _mathLinesForStep(String raw) {
  final repaired = SolutionMath.repairCommonArtifacts(raw);
  final chain = SolutionMath.splitEquationChain(repaired);
  if (chain.isEmpty) {
    return repaired.trim().isEmpty ? const [] : [repaired.trim()];
  }
  return chain.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
}

/// Character-count width estimate, adjusted for the two patterns that
/// render far narrower than their raw character count suggests: a
/// parenthesized fraction `(1/15)` typesets as a compact stacked fraction
/// (about as wide as its widest part, not numerator+slash+denominator),
/// and an exponent `^6`/`^{12}` typesets as a small superscript. Without
/// this, sections with many fraction/exponent terms (every VIM polynomial
/// answer) report a "longest line" far to the right of where the equation
/// actually ends on screen — dragging the divider and the swipe stop with it.
double _estimateTextWidth(String text, double fontSize) {
  var t = text;
  t = t.replaceAllMapped(
    RegExp(r'\(?(\d+)\)?\s*/\s*\(?(\d+)\)?'),
    (m) => '#' * (math.max(m.group(1)!.length, m.group(2)!.length) + 1),
  );
  t = t.replaceAllMapped(
    RegExp(r'\^\{?[0-9a-zA-Z+\-]+\}?'),
    (m) => '^' * (1 + (m.group(0)!.length / 2).round()),
  );
  return math.min(math.max(t.length * fontSize * 0.52, fontSize * 4), 1600);
}

double _computeLongestLineRight(
  List<PreparedBoardStep> steps,
  double fontSize,
) {
  const equationStart = 12.0;
  var longest = equationStart;
  for (final step in steps) {
    for (final line in step.lines) {
      longest = math.max(longest, line.leftPad + line.widthEstimate);
    }
  }
  return longest;
}
