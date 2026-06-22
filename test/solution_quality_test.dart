import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';
import 'package:volterra_vim_solver/solution_quality.dart';
import 'package:volterra_vim_solver/vim_prompts.dart';

void main() {
  group('SolutionQuality', () {
    test('detects decimal approximations', () {
      expect(
        SolutionQuality.hasDecimalApproximations(r'y_2(x) = 4.666667 x^3'),
        isTrue,
      );
      expect(
        SolutionQuality.hasDecimalApproximations(r'y_2(x) = \frac{14}{3} x^3'),
        isFalse,
      );
    });

    test('flags first kind using second kind formula', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)y(t) dt = x^2');
      final steps = [
        '##SECTION:y1',
        r'y_1(x) = x^2 + \int_0^x y_0(t) dt',
      ];
      expect(
        SolutionQuality.evaluate(steps, input: input).shouldRetry,
        isTrue,
      );
    });

    test('defectiveSections flags ans with unevaluated integral', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)y(t) dt = x^2');
      final steps = [
        '##SECTION:y0',
        'y_0(x) = 0',
        '##SECTION:y1',
        'y_1(x) = x^2',
        '##SECTION:ans',
        'y(x) = x^2 + ∫_0^x t dt',
      ];
      expect(SolutionQuality.defectiveSections(steps, input), contains('ans'));
    });

    test('sectionIssues flags minus-sign equations solved with plus', () {
      final input = EquationInput.fromRaw(
        r'u(x) = 3/2 x - 1/3 - ∫_0^1 (x-t)u(t) dt',
      );
      final snippet = 'u_1(x) = 3/2 x - 1/3 + ∫_0^1 (x-t)u_0(t) dt';
      expect(
        SolutionQuality.sectionIssues(snippet, input, sectionKey: 'y1'),
        isNotEmpty,
      );
    });

    test('ansInconsistentWithLastIterate detects mismatched final answer', () {
      final input = EquationInput.fromRaw(
        r'∫_0^x (x-t)y(t) dt = x',
        iterationCount: 1,
      );
      final steps = [
        '##SECTION:y0',
        'y_0(x) = 0',
        '##SECTION:y1',
        '##LABEL:Result',
        'y_1(x) = x',
        '##SECTION:ans',
        'y(x) = x^2',
      ];
      expect(
        SolutionQuality.ansInconsistentWithLastIterate(steps, input),
        isTrue,
      );
    });

    test('defectiveSections cascades downstream when y1 is bad', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)y(t) dt = x^2');
      final steps = [
        '##SECTION:y0',
        'y_0(x) = 0',
        '##SECTION:y1',
        'y_1(x) = t',
        '##SECTION:y2',
        'y_2(x) = x',
        '##SECTION:ans',
        'y(x) = x',
      ];
      final bad = SolutionQuality.defectiveSections(steps, input);
      expect(bad, contains('y1'));
      expect(bad, contains('y2'));
      expect(bad, contains('ans'));
    });
  });

  group('VimPrompts shapes', () {
    test('classifies compound second kind', () {
      final input = EquationInput.fromRaw(
        r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2[y(t) + t dy(t)/dt + t^2] dt',
      );
      expect(VimPrompts.shapeOf(input), VimEquationShape.secondKindCompound);
      expect(VimPrompts.solveContext(input), contains('compound ∫ G'));
    });

    test('classifies first kind linear', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)^2 y(t) dt = x^3');
      expect(VimPrompts.shapeOf(input), VimEquationShape.firstKindLinear);
    });

    test('forSolve normalizes raw preview equation', () {
      final input = EquationInput.fromRaw('∫₀ˣ (x-t)y(t) dt = x²');
      final solved = input.forSolve();
      expect(solved.normalizedRawEquation, contains('∫_0^x'));
      expect(VimPrompts.equationLockLine(solved), contains('PREVIEW EQUATION'));
    });

    test('fixed upper limit uses VIM Picard in solveContext', () {
      final input = EquationInput.fromRaw(
        r'u(x) = 3/2 x - 1/3 - ∫_0^1 (x-t)u(t) dt',
      );
      expect(input.hasFixedUpperLimit, isTrue);
      final ctx = VimPrompts.solveContext(input);
      expect(ctx, contains('VIM'));
      expect(ctx, contains('Picard'));
      expect(ctx, contains('∫_0^1'));
      expect(ctx, contains('Fredholm'));
    });
  });
}
