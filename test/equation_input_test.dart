import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';

void main() {
  group('EquationInput', () {
    test('first kind backend matches standard form', () {
      const input = EquationInput(
        fx: 'x^2',
        kernel: 'x - t',
        yTermFirstKind: 'y(t)',
        yTermSecondKind: '',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
      );
      expect(input.isFirstKind, isTrue);
      expect(input.isSecondKind, isFalse);
      expect(
        input.buildBackend(),
        '∫_0^x x - t y(t) dt = x^2',
      );
      expect(input.unknownLhs, 'y(x)');
    });

    test('second kind backend uses solution lhs', () {
      const input = EquationInput(
        fx: 'x',
        kernel: '1',
        yTermFirstKind: '',
        yTermSecondKind: 'y(t)',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
      );
      expect(input.isSecondKind, isTrue);
      expect(input.buildBackend(), 'y(x) = x + ∫_0^x 1 y(t) dt');
    });

    test('second kind backend supports minus before integral', () {
      const input = EquationInput(
        fx: '1',
        kernel: '(t-τ)',
        yTermFirstKind: '',
        yTermSecondKind: 'y(τ)',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 'τ',
        unknownLhsOverride: 'y(t)',
        integralSign: '-',
      );
      expect(
        input.buildBackend(),
        'y(t) = 1 - ∫_0^x (t-τ) y(τ) dτ',
      );
    });

    test('iteration count clamps and validates', () {
      const input = EquationInput(
        fx: 'x',
        kernel: '1',
        yTermFirstKind: 'y(t)',
        yTermSecondKind: '',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
        iterationCount: 5,
      );
      expect(input.effectiveIterations, 5);
      expect(EquationInput.parseIterationCount('3'), 3);
      expect(EquationInput.parseIterationCount('0'), 1);
      expect(EquationInput.parseIterationCount('12'), 10);
      expect(EquationInput.parseIterationCount('13'), 10);
    });

    test('validate rejects both y-terms filled', () {
      const input = EquationInput(
        fx: 'x',
        kernel: '1',
        yTermFirstKind: 'y(t)',
        yTermSecondKind: 'y(t)',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
      );
      expect(input.validate(), contains('only one'));
    });
  });

  group('EquationParser.classifyKind', () {
    test('first kind: integral on LHS', () {
      expect(
        EquationParser.classifyKind('∫_0^x (x-t)y(t)dt=x^2'),
        VolterraEquationKind.first,
      );
      expect(
        EquationParser.classifyKind(r'\int_0^x (x-t) u(t) dt = x^2'),
        VolterraEquationKind.first,
      );
    });

    test('second kind: unknown(x) = f + integral', () {
      expect(
        EquationParser.classifyKind('y(x)=x+∫_0^x y(t)dt'),
        VolterraEquationKind.second,
      );
      expect(
        EquationParser.classifyKind('u(x)=sin(x)+∫_0^x (x-t)u(t)dt'),
        VolterraEquationKind.second,
      );
    });

    test('second kind without y in name: R(x) = ... + ∫', () {
      expect(
        EquationParser.classifyKind('R(x)=1+∫_0^x K(x,t)dt'),
        VolterraEquationKind.second,
      );
    });

    test('isFirstKind / isSecondKind delegate to classifyKind', () {
      expect(EquationParser.isFirstKind('∫_0^x y(t)dt=0'), isTrue);
      expect(EquationParser.isSecondKind('y(x)=∫_0^x y(t)dt'), isTrue);
    });
  });

  group('EquationInput without y-term', () {
    test('uses kindHint and defaults integrand to y(t)', () {
      const input = EquationInput(
        fx: 'x^2',
        kernel: 'x-t',
        yTermFirstKind: '',
        yTermSecondKind: '',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
        kindHint: 'first',
      );
      expect(input.isFirstKind, isTrue);
      expect(input.activeYTerm, 'y(t)');
      expect(input.buildBackend(), '∫_0^x x-t y(t) dt = x^2');
    });

    test('kindHint second builds second-kind backend', () {
      const input = EquationInput(
        fx: 'x',
        kernel: '1',
        yTermFirstKind: '',
        yTermSecondKind: '',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
        kindHint: 'second',
      );
      expect(input.isSecondKind, isTrue);
      expect(input.buildBackend(), 'y(x) = x + ∫_0^x 1 y(t) dt');
    });
  });

  group('EquationParser.resolveKindFromOcr', () {
    test('rawEquation overrides wrong equationType', () {
      expect(
        EquationParser.resolveKindFromOcr(
          rawEquation: 'u(x)=x+∫_0^x u(t)dt',
          equationType: 'firstKind',
          fx: 'x',
          kernel: '1',
          yTerm: 'u(t)',
          lowerLimit: '0',
          upperLimit: 'x',
          integrationVar: 't',
        ),
        VolterraEquationKind.second,
      );
    });

    test('y(x) as yTerm suggests second kind', () {
      expect(
        EquationParser.resolveKindFromOcr(
          equationType: '',
          fx: 'x',
          kernel: '1',
          yTerm: 'y(x)',
          lowerLimit: '0',
          upperLimit: 'x',
          integrationVar: 't',
        ),
        VolterraEquationKind.second,
      );
    });
  });

  group('solutionHasSquaredLhsDefects', () {
    test('flags wrong sqrt split and integrals in ans', () {
      expect(
        EquationParser.solutionHasSquaredLhsDefects(const [
          '##SECTION:ans',
          r'u(x) = \sqrt{x} + \int_0^x (x-t) \sqrt{t} dt',
        ]),
        isTrue,
      );
      expect(
        EquationParser.solutionHasSquaredLhsDefects(const [
          '##SECTION:y1',
          r'u_1(x) = \sqrt{x} + \frac{4}{15} x^{5/2}',
        ]),
        isTrue,
      );
      expect(
        EquationParser.solutionHasSquaredLhsDefects(const [
          '##SECTION:y1',
          r'J_0(x) = \frac{4}{15} x^{5/2}',
          r'u_1(x) = \sqrt{x + \frac{4}{15} x^{5/2}}',
          '##SECTION:ans',
          r'u(x) \approx \sqrt{x} + \frac{2}{15} x^{2}',
        ]),
        isFalse,
      );
    });
  });

  group('convertAnswerToFunctionForm', () {
    test('does not double sqrt when RHS already starts with sqrt', () {
      const userLhs = r'(u(x))^{2}';
      final out = EquationParser.convertAnswerToFunctionForm(
        userLhs: userLhs,
        answerLine: r'(u(x))^{2} = \sqrt{x} + \frac{4}{15} x^{5/2}',
        functionHead: 'u',
        outerVar: 'x',
      );
      expect(out, r'u(x) = \sqrt{x} + \frac{4}{15} x^{5/2}');
      expect(out, isNot(contains(r'\sqrt{\sqrt')));
    });

    test('keeps u(x) = when model already solved for u', () {
      const line = r'u(x) = \sqrt{x} + \frac{4}{15} x^{5/2}';
      expect(
        EquationParser.convertAnswerToFunctionForm(
          userLhs: r'(u(x))^{2}',
          answerLine: line,
          functionHead: 'u',
          outerVar: 'x',
        ),
        line,
      );
    });
  });
}
