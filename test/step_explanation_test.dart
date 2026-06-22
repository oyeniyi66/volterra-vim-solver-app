import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/step_explanation.dart';
import 'package:volterra_vim_solver/volterra_notation.dart';

void main() {
  final u = VolterraNotation.fromYTerm(
    'u(t)',
    outerVar: 'x',
    fullLhs: r'(u(x))^{2}',
  );

  group('StepExplanation.contextual', () {
    test('prefers API note when provided', () {
      expect(
        StepExplanation.contextual(
          label: 'Integrate',
          latex: r'J_0(x)=\int_0^x t\,dt',
          sectionKey: 'y1',
          apiNote: 'Set up the correction functional',
        ),
        'Set up the correction functional',
      );
    });

    test('detects integral setup without J symbol', () {
      final note = StepExplanation.contextual(
        label: 'Integrate',
        latex: r'J_0(x)=\int_{0}^{x} (x-t) u_0(t)\,dt',
        sectionKey: 'y1',
        notation: u,
      );
      expect(note.toLowerCase(), contains('integral'));
      expect(note, isNot(contains('J₀')));
    });

    test('detects squared iterate with correction', () {
      final note = StepExplanation.contextual(
        label: 'Solve',
        latex: r'(u_1(x))^2 = x + J_0(x)',
        sectionKey: 'y1',
        notation: u,
      );
      expect(note.toLowerCase(), contains('squared'));
      expect(note, contains('u₁'));
    });

    test('detects sqrt solve for next iterate', () {
      final note = StepExplanation.contextual(
        label: 'Solve',
        latex: r'u_1(x) = \sqrt{x + J_0(x)}',
        sectionKey: 'y1',
        notation: u,
      );
      expect(note.toLowerCase(), contains('solve'));
      expect(note, contains('u₁'));
    });

    test('y0 initial note uses u₀ not u₋₁', () {
      final note = StepExplanation.contextual(
        label: 'Initial guess',
        latex: r'u_0(x) = \sqrt{x}',
        sectionKey: 'y0',
        notation: u,
      );
      expect(note, contains('u₀'));
      expect(note, isNot(contains('u₋')));
    });

    test('simplify label references previous iterate', () {
      final note = StepExplanation.contextual(
        label: 'Simplify',
        latex: r'u_1(x) = \sqrt{x} + \frac{4}{15} x^{5/2}',
        sectionKey: 'y1',
        notation: u,
      );
      expect(note, contains('u₀'));
    });
  });
}
