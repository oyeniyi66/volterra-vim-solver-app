import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';
import 'package:volterra_vim_solver/solution_math.dart';
import 'package:volterra_vim_solver/vim_prompts.dart';
import 'package:volterra_vim_solver/volterra_notation.dart';

void main() {
  group('LatexUtils.normalizeUserEquation', () {
    test('unicode integral limits ∫₀ˣ', () {
      expect(
        LatexUtils.normalizeUserEquation('u(x)=1+∫₀ˣ u(t)dt'),
        'u(x)=1+∫_0^x u(t)dt',
      );
    });

    test('unicode fixed upper limit ∫₀¹', () {
      expect(
        LatexUtils.normalizeUserEquation('∫₀¹ u(t)dt'),
        '∫_0^1 u(t)dt',
      );
    });

    test('unicode superscripts x³ and eˣ', () {
      expect(
        LatexUtils.normalizeUserEquation('x³+eˣ'),
        'x^3+e^x',
      );
    });

    test('middle dot to asterisk', () {
      expect(
        LatexUtils.normalizeUserEquation('3/2·x'),
        '3/2*x',
      );
    });
  });

  group('LatexUtils.equationToLatex free-form', () {
    test('second kind with unicode limits', () {
      final out = LatexUtils.equationToLatex('u(x) = 1 + ∫₀ˣ u(t)dt');
      expect(out, contains(r'\int_{0}^{x}'));
      expect(out, contains('u(t)'));
    });

    test('first kind with x on LHS', () {
      final out = LatexUtils.equationToLatex('x = ∫₀ˣ (1+x-t)u(t)dt');
      expect(out, contains(r'\int_{0}^{x}'));
    });

    test('pi upper limit', () {
      final out = LatexUtils.equationToLatex(
        'x + 1 - π/2 = ∫_0^(π/2) (x-t)u(t)dt',
      );
      expect(out, contains(r'\pi'));
      expect(out, contains(r'\int_{0}^{'));
      expect(out, contains(r'\pi'));
    });

    test('sqrt and fractional power kernel', () {
      final out = LatexUtils.equationToLatex(
        'x^3 + sqrt(x) = ∫_0^x 1/(x-t)^(1/5) * u(t)dt',
      );
      expect(out, contains(r'\sqrt'));
      expect(out, contains(r'\frac'));
    });

    test('weakly singular Abel kernel', () {
      final out = LatexUtils.equationToLatex(
        'u(x) = 1 + x^2 + ∫_0^x 1/sqrt(x-t) * u(t)dt',
      );
      expect(out, contains(r'\int_{0}^{x}'));
      expect(out, contains(r'\frac'));
    });

    test('two-digit exponent stays whole instead of splitting (x^12 bug)', () {
      final out = LatexUtils.equationToLatex('y(x) = x^3 + x^12/9979200');
      expect(out, contains(r'x^{12}'));
      expect(out, isNot(contains(r'^{1}')));
    });
  });

  group('EquationParser.fieldsFromEquation', () {
    test('parses second kind with minus before integral', () {
      final f = EquationParser.fieldsFromEquation(
        'y(t) = 1 - ∫_0^x (t-τ)y(τ) dτ',
      );
      expect(f['integralSign'], '-');
      expect(f['fx'], '1');
      expect(f['unknownLhs'], 'y(t)');
      expect(f['lowerLimit'], '0');
      expect(f['upperLimit'], 'x');
    });

    test('parses second kind with plus before integral', () {
      final f = EquationParser.fieldsFromEquation(
        'u(x) = 1 + ∫_0^x u(t) dt',
      );
      expect(f['integralSign'], '+');
      expect(f['fx'], '1');
      expect(f['yTerm'], 'u(t)');
    });

    test('parses example 5 with minus', () {
      final f = EquationParser.fieldsFromEquation(
        'u(x) = 3/2 x - 1/3 - ∫_0^1 (x-t)u(t)dt',
      );
      expect(f['integralSign'], '-');
      expect(f['fx'], contains('3/2'));
      expect(f['upperLimit'], '1');
      expect(f['yTerm'], 'u(t)');
    });
  });

  group('EquationParser.normalizeOcrFields', () {
    test('reparse rawEquation overrides bad OCR fields (example 5)', () {
      final normalized = EquationParser.normalizeOcrFields({
        'rawEquation': 'u(x) = 3/2 x - 1/3 - ∫_0^1 (x-t)u(t)dt',
        'fx': '3 - 2x',
        'kernel': '(x-t)',
        'yTerm': '[u(t)(u(x)-t)]',
        'unknownLhs': 'u(x)',
        'lowerLimit': '0',
        'upperLimit': 'x',
        'integrationVar': 't',
        'equationType': 'secondKind',
      });
      expect(normalized['yTerm'], 'u(t)');
      expect(normalized['fx'], contains('3/2'));
      expect(normalized['upperLimit'], '1');
      final resolved = EquationParser.resolvedOcrEquation(normalized);
      expect(resolved, contains('∫_0^1'));
      expect(resolved, isNot(contains('u(x)-t')));
    });

    test('sanitizeOcrIntegrand strips outer variable hallucination', () {
      expect(
        EquationParser.sanitizeOcrIntegrand('[u(t)(u(x)-t)]', 't', 'x'),
        'u(t)',
      );
    });

    test('repair minus before integral when OCR flips to plus', () {
      final normalized = EquationParser.normalizeOcrFields({
        'rawEquation': 'y(t) = 1 + ∫_0^x (t-τ)y(τ)dt',
        'fx': '1 -',
        'kernel': '(t-τ)',
        'yTerm': 'y(τ)',
        'unknownLhs': 'y(t)',
        'lowerLimit': '0',
        'upperLimit': 'x',
        'integrationVar': 'τ',
        'equationType': 'secondKind',
      });
      expect(normalized['integralSign'], '-');
      expect(normalized['rawEquation'], contains('- ∫'));
      expect(normalized['rawEquation'], isNot(contains('1 + ∫')));
    });
  });

  group('EquationInput.fromRaw', () {
    test('accepts any equation without validate errors', () {
      final input = EquationInput.fromRaw(
        'u(x) = 3/2*x - 1/3 - ∫_0^1 (x-t)u(t)dt',
      );
      expect(input.validate(), isNull);
      expect(input.buildBackend(), contains('∫_0^1'));
    });

    test('classifies first kind when integral on LHS', () {
      final input = EquationInput.fromRaw('1/6*x^3 = ∫_0^x (x-t)u(t)dt');
      expect(input.isFirstKind, isTrue);
    });

    test('classifies second kind standard form', () {
      final input = EquationInput.fromRaw('u(x) = 1 + ∫_0^x u(t)dt');
      expect(input.isSecondKind, isTrue);
    });

    test('buildLatex produces renderable output', () {
      final input = EquationInput.fromRaw('u(x) = e^x + e - 1 - ∫_0^1 u(t)dt');
      final latex = input.buildLatex();
      expect(latex, contains(r'\int'));
      expect(latex, isNotEmpty);
    });

    test('manual second kind with minus before integral', () {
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
      expect(input.buildBackend(), contains('1 - ∫'));
      expect(input.buildBackend(), isNot(contains('1 + ∫')));
      final latex = input.buildLatex();
      expect(latex, contains('1 -'));
    });

    test('equationToLatex preserves minus before integral', () {
      final out = LatexUtils.equationToLatex(
        'y(t) = 1 - ∫_0^x (t-τ)y(τ)dt',
      );
      expect(out, contains('1 -'));
      expect(out, isNot(contains('1 +')));
    });
  });

  group('compound integrand VIM', () {
    const eq =
        r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2[y(t) + t dy(t)/dt + t^2] dt';

    test('detects derivative-in-bracket integrand', () {
      final input = EquationInput.fromRaw(eq);
      expect(input.effectiveVar, 't');
      expect(input.hasCompoundIntegrand, isTrue);
      expect(
        input.integralIntegrandExpression,
        contains('['),
      );
      expect(
        input.integralIntegrandExpression.toLowerCase(),
        contains('dy'),
      );
    });

    test('equationToReadable avoids LaTeX commands', () {
      final readable = LatexUtils.equationToReadable(
        r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2[y(t) + t dy(t)/dt + t^2] dt',
      );
      expect(readable, isNot(contains(r'\frac')));
      expect(readable, isNot(contains(r'\int')));
      expect(readable, contains('∫'));
      expect(readable, contains('x³'));
    });

    test('snippetToReadable formats fractions for students', () {
      final s = LatexUtils.snippetToReadable(
        r'u(x)=\frac{3}{2}x-\frac{1}{3}-\int_0^1 (x-t)u(t)dt',
      );
      expect(s, contains('3/2'));
      expect(s, contains('⅓'));
      expect(s, isNot(contains('(3)/(2)')));
      expect(s, isNot(contains(r'\frac')));
    });

    test('buildReadable uses plain form', () {
      final input = EquationInput.fromRaw(
        r'∫_0^x (x-t)y(t) dt = x^2',
      );
      expect(input.isFirstKind, isTrue);
      expect(input.buildReadable(), isNot(contains(r'\int')));
      expect(EquationParser.vimMethodologyFor(input), contains('FIRST KIND'));
    });

    test('vimMethodologyFor includes compound ∫ rules', () {
      final input = EquationInput.fromRaw(eq);
      final m = EquationParser.vimMethodologyFor(input);
      expect(m, contains('COMPOUND'));
      expect(m, contains('FORBIDDEN'));
      expect(m, contains('d${input.iterateSymbol}_n'));
    });

    test('repairSplitIntegrandBrackets fixes OCR early bracket close', () {
      const broken =
          r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2 [y(t)] + t dy(t)/dt + t^2 dt';
      const fixed =
          r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2[y(t) + t dy(t)/dt + t^2] dt';
      expect(
        EquationParser.repairSplitIntegrandBrackets(broken),
        fixed,
      );
      expect(
        LatexUtils.normalizeUserEquation(broken),
        fixed,
      );
    });

    test('integrand extraction uses terminal dt not dy/dt', () {
      const eq =
          r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2[y(t) + t dy(t)/dt + t^2] dt';
      final g = EquationParser.integrandInsideIntegral(eq, 't');
      expect(g, contains('dy'));
      expect(g, contains('t^2'));
      expect(g, isNot(endsWith('+')));
    });

    test('normalizeOcrFields repairs broken compound bracket equation', () {
      final data = EquationParser.normalizeOcrFields({
        'rawEquation':
            r'y(x) = x^3 + 2x + ∫_0^x (x-t)^2 [y(t)] + t dy(t)/dt + t^2 dt',
        'fx': 'x^3 + 2x',
        'kernel': '(x-t)^2',
        'yTerm': 'y(t)',
        'unknownLhs': 'y(x)',
        'lowerLimit': '0',
        'upperLimit': 'x',
        'integrationVar': 't',
        'equationType': 'secondKind',
      });
      expect(data['rawEquation'], contains('[y(t) + t dy(t)/dt + t^2]'));
      expect(data['rawEquation'], isNot(contains('[y(t)] +')));
      final input = EquationInput.fromRaw(data['rawEquation']!);
      expect(input.hasCompoundIntegrand, isTrue);
    });

    test('integrandWithIterate uses full G for first kind raw equation', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)^2 y(t) dt = x^3');
      final h = input.iterateSymbol;
      final g = input.integrandWithIterate(h, 0);
      expect(g, contains('(x-t)^2'));
      expect(g, contains('${h}_0(t)'));
      expect(g, isNot(contains('y(t)')));
    });

    test('VimPrompts.solveContext includes equation and full integrand', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)^2 y(t) dt = x^3');
      final ctx = VimPrompts.solveContext(input);
      expect(ctx, contains('(x-t)^2'));
      expect(ctx, contains('FIRST KIND'));
      expect(ctx, contains('FORBIDDEN'));
      expect(ctx, contains(input.buildBackend()));
    });

    test('repairLatex converts (1)/(15) to frac', () {
      // x^6 is folded into the numerator so the fraction reads "x^6 over
      // 15", not "one fifteenth, times x^6".
      expect(
        SolutionMath.repairLatexForMathTex(r'y_1(x)=(1)/(15)x^6'),
        contains(r'\frac{x^{6}}{15}'),
      );
    });

    test('repairLatex converts (4)/(15) beside existing frac', () {
      expect(
        SolutionMath.repairLatexForMathTex(
          r'y_1(x)=\frac{dy(t)}{dt}+(4)/(15)x^6',
        ),
        contains(r'\frac{4x^{6}}{15}'),
      );
    });

    test('first kind raw equation uses y from integrand not x from limits', () {
      final input = EquationInput.fromRaw(
        r'∫_0^x (x-t)^2 y(t) dt = x^3',
      );
      expect(input.isFirstKind, isTrue);
      expect(input.iterateSymbol, 'y');
      expect(input.iterateLhs, 'y(x)');
      expect(
        EquationParser.functionHeadFromLhs(input.unknownLhs),
        isNull,
      );
      final notation = VolterraNotation.fromEquationInput(input);
      expect(notation.functionHead, 'y');
      expect(notation.lhs, 'y(x)');
    });

    test('convertAnswer fixes x(t) final line to y(x)', () {
      final fixed = EquationParser.convertAnswerToFunctionForm(
        userLhs: 'y(x)',
        answerLine: r'x(t) = 3t^3 - (t^6)/(20) + (t^9)/(15120)',
        functionHead: 'y',
        outerVar: 'x',
        innerVar: 't',
      );
      expect(fixed, contains('y(x)'));
      expect(fixed, contains('3x^3'));
      expect(fixed, isNot(contains('x(t)')));
    });

    test('detects compound integrand solution defects', () {
      final input = EquationInput.fromRaw(eq);
      expect(
        EquationParser.solutionHasCompoundIntegrandDefects(
          [
            '##SECTION:y1',
            r'y_1(x) = t^3 + 2t',
            r'y_1(x) = x^3 + 2x + (4)/(15)x^6',
          ],
          input: input,
        ),
        isTrue,
      );
      expect(
        EquationParser.sectionHasCompoundIntegrandDefects(
          r'y_1(x) = t^3 + 2t',
          input,
        ),
        isTrue,
      );
    });
  });
}
