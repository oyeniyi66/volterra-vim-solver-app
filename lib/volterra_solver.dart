import 'equation_utils.dart';
import 'openai_service.dart';
import 'solution_parser.dart';
import 'solution_quality.dart';
import 'solution_worker.dart';
import 'vim_prompts.dart';

/// Routes solving through OpenAI VIM — exactly one API call per solve. No
/// retry-on-verification-failure: accuracy is the prompt's job (see
/// VimPrompts.fullSolvePrompt's built-in self-check step), not a second
/// round trip.
class VolterraSolver {
  final OpenAIService _openAI;

  VolterraSolver({required OpenAIService openAI}) : _openAI = openAI;

  Future<List<String>> solve(
    String backendEquation, {
    bool? isFirstKind,
    int iterationCount = EquationInput.defaultIterations,
  }) async {
    final backend = backendEquation.trim();
    if (backend.isEmpty) {
      return const ['No solution returned'];
    }
    return solveInput(
      EquationInput.fromRaw(
        backend,
        iterationCount: iterationCount,
      ),
    );
  }

  Future<List<String>> solveInput(EquationInput input) async {
    final resolved = input.forSolve();
    final backend = resolved.buildBackend().trim();
    if (backend.isEmpty) {
      return const [
        'Could not read the equation from preview. Go back and check your input.',
      ];
    }

    final eqType = resolved.isFirstKind ? 'First Kind' : 'Second Kind';

    final steps = await _openAI.solveEquation(
      VimPrompts.fullSolvePrompt(resolved),
      eqType,
      isFirstKind: resolved.isFirstKind,
      iterationCount: resolved.effectiveIterations,
      phaseSystemPrompt: VimPrompts.phaseSystemPrompt(resolved),
      heavyPhase: VimPrompts.isHeavy(resolved),
    );

    // Local-only fix, no extra API call: ans must match the last iterate.
    final aligned = _alignAnswerWithLastIterate(steps, resolved);

    return SolutionWorker.normalizeSolutionSteps(steps: aligned, input: resolved);
  }

  /// Deterministic fix: ans must match the last delivered iterate.
  List<String> _alignAnswerWithLastIterate(
    List<String> steps,
    EquationInput input,
  ) {
    if (input.lhsIsSquaredOnFunction) return steps;
    if (!SolutionQuality.ansInconsistentWithLastIterate(steps, input)) {
      return steps;
    }
    final n = highestDeliveredIterateIndex(steps);
    if (n < 1) return steps;
    final last = iterateResultLine(steps, 'y$n', input);
    if (last == null) return steps;
    return mergeSolutionRawSteps(
      steps,
      buildAnsLinesFromIterateResult(input, last),
    );
  }
}
