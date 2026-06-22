import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';
import 'package:volterra_vim_solver/solution_math.dart';
import 'package:volterra_vim_solver/solution_parser.dart';
import 'package:volterra_vim_solver/volterra_notation.dart';

void main() {
  group('alignVolterraNotationSafe', () {
    final n = VolterraNotation.fromYTerm('y(t)', outerVar: 'x');

    test('aligns iterates outside integrals', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'y_1(t) = x^2',
        notation: n,
      );
      expect(out, contains('y_{1}(x)'));
      expect(out, isNot(contains('y_{1}(t)')));
    });

    test('preserves inner variable inside integral', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'R(x)=\int_0^x (x-t) y_1(t) dt - x^2',
        notation: n,
      );
      expect(out, contains('y_{1}(t)'));
      expect(out, contains(r'\int'));
      expect(out, contains('R(x)'));
    });
  });

  group('sanitizeForMathTex fraction coefficients', () {
    test('y_1(x) = x^3 + x^6/60 renders the coefficient as a stacked \\frac', () {
      final n = VolterraNotation.fromYTerm('y(t)', outerVar: 'x');
      final out = SolutionMath.sanitizeForMathTex(
        'y_1(x) = x^3 + x^6/60',
        notation: n,
        sectionKey: 'y1',
      );
      expect(out, contains(r'\frac{x^{6}}{60}'));
      expect(out, isNot(contains('x^{6}/60')));
    });
  });

  group('remapOuterVarMisusedAsIterate', () {
    test('fixes x_0(t) to y_0(x) outside integrals', () {
      final n = VolterraNotation.fromYTerm('y(t)', outerVar: 'x');
      final out = SolutionMath.sanitizeForMathTex(
        r'x_0(t) = 0',
        notation: VolterraNotation(
          functionHead: 'y',
          outerVar: 'x',
          innerVar: 't',
          integrand: 'y(t)',
          lhs: 'y(x)',
        ),
      );
      expect(out, contains('y_{0}(x)'));
      expect(out, isNot(contains('x_{0}(t)')));
    });
  });

  group('remapModelIterateLetter', () {
    test('maps model y_n to user u_n', () {
      final u = VolterraNotation.fromYTerm('u(t)', outerVar: 'x');
      final out = SolutionMath.sanitizeForMathTex(
        r'y_1(x) = x + \int_0^x (x-t) y_0(t) dt',
        notation: u,
      );
      expect(out, contains('u_{1}(x)'));
      expect(out, contains('u_{0}(t)'));
      expect(out, isNot(contains('y_{1}')));
    });
  });

  group('alignSectionIterateSymbol', () {
    final u = VolterraNotation.fromYTerm('u(t)', outerVar: 'x');

    test('y1 section maps bare u(x) to u_1(x)', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'u(x) = x^2',
        notation: u,
        sectionKey: 'y1',
      );
      expect(out, contains('u_{1}(x)'));
      expect(out, isNot(contains(RegExp(r'u\(x\)'))));
    });

    test('y0 section maps bare u(x) to u_0(x)', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'u(x) = 0',
        notation: u,
        sectionKey: 'y0',
      );
      expect(out, contains('u_{0}(x)'));
    });

    test('ans section keeps bare u(x)', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'u(x) = \sin(x)',
        notation: u,
        sectionKey: 'ans',
      );
      expect(out, contains('u(x)'));
      expect(out, isNot(contains('u_{1}')));
    });

    test('ans section uses \\approx, not =, for the final answer', () {
      // The displayed final answer is the N-th VIM iterate (a truncated
      // series), not an exact closed form, so it should read u(x) ≈ ...
      final out = SolutionMath.sanitizeForMathTex(
        'u(x) = x^3 + x^6/60',
        notation: u,
        sectionKey: 'ans',
      );
      expect(out, contains(r'\approx'));
      expect(out, isNot(contains('u(x) =')));
    });

    test('non-ans sections keep = (only the final answer uses \\approx)', () {
      final out = SolutionMath.sanitizeForMathTex(
        'u(x) = x^3 + x^6/60',
        notation: u,
        sectionKey: 'y2',
      );
      expect(out, isNot(contains(r'\approx')));
    });

    test('y2 section maps model y(x) to u_2(x)', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'y(x) = x^3',
        notation: u,
        sectionKey: 'y2',
      );
      expect(out, contains('u_{2}(x)'));
    });

    test('y2 section prefixes bare = line with u_2(x)', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'= x^3 + 2x',
        notation: u,
        sectionKey: 'y2',
      );
      expect(out, startsWith('u_{2}(x) ='));
    });

    test('y1 section fixes wrong y_2(x) lhs to y_1(x)', () {
      final n = VolterraNotation.fromYTerm('y(t)', outerVar: 'x');
      final out = SolutionMath.sanitizeForMathTex(
        r'y_2(x) = x^2',
        notation: n,
        sectionKey: 'y1',
      );
      expect(out, startsWith('y_{1}(x) ='));
    });
  });

  group('repairCommonArtifacts', () {
    test('fixes sqrt equals corruption', () {
      final out = SolutionMath.repairCommonArtifacts(
        r'u(x) = √= = √x + \frac{2}{15} x^{2}',
      );
      expect(out, isNot(contains('√=')));
      expect(out.replaceAll(RegExp(r'\s+'), ' '), contains('u(x) ='));
      expect(out, contains('√x'));
    });
  });

  group('ensureFinalAnswerSection', () {
    test('replaces defective ans with best iterate approx', () {
      const input = EquationInput(
        fx: 'x',
        kernel: '(x-t)',
        yTermFirstKind: '',
        yTermSecondKind: 'u(t)',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
        iterationCount: 3,
        unknownLhsOverride: r'(u(x))^{2}',
      );
      final steps = SolutionMath.ensureFinalAnswerSection(
        [
          '##SECTION:y3',
          r'u_3(x) \approx \sqrt{x} + \frac{2}{15} x^{2} + \frac{1}{180} x^{7/2} + \frac{1}{4455} x^{5}',
          '##SECTION:ans',
          r'u(x) = √= = √x + \frac{2}{15} x^{2}',
        ],
        input: input,
      );
      final ans = steps
          .skipWhile((l) => l.trim().toLowerCase() != '##section:ans')
          .skip(1)
          .where((l) => !l.trim().startsWith('##'))
          .join('\n');
      expect(ans, isNot(contains('√=')));
      // Final answer is the N-th iterate's approximation, not an exact
      // closed form, so it reads u(x) ≈ ... — not u(x) = ...
      expect(ans, contains(r'u(x) \approx'));
      expect(ans, contains(r'\sqrt{x}'));
    });
  });

  group('enforceUserSymbols', () {
    final u = VolterraNotation.fromYTerm(
      'u(t)',
      outerVar: 'x',
      fullLhs: r'(u(x))^{2}',
    );

    test('maps Jo and J0 sqrt lines to u_0', () {
      expect(
        SolutionMath.sanitizeForMathTex(
          r'Jo(x) = \sqrt{x}',
          notation: u,
          sectionKey: 'y0',
        ),
        contains('u_{0}(x)'),
      );
      expect(
        SolutionMath.sanitizeForMathTex(
          r'J_0(x) = \sqrt{x}',
          notation: u,
          sectionKey: 'y0',
        ),
        contains('u_{0}(x)'),
      );
    });

    test('strips J from integral setup line', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'J_0(x)=\int_{0}^{x} (x-t)\sqrt{t}\,dt',
        notation: u,
        sectionKey: 'y1',
      );
      expect(out, isNot(contains('J_{0}')));
      expect(out, contains(r'\int_{0}^{x}'));
    });

    test('replaces J in squared equation with user symbols', () {
      final note = VolterraNotation(
        functionHead: 'u',
        outerVar: 'x',
        innerVar: 't',
        integrand: r'\sqrt{t}',
        lhs: r'(u(x))^{2}',
        integralLower: '0',
        integralUpper: 'x',
        kernelExpr: r'(x-t)\sqrt{t}',
      );
      final out = SolutionMath.sanitizeForMathTex(
        r'(u_1(x))^2 = x + J_0(x)',
        notation: note,
        sectionKey: 'y1',
      );
      expect(out, isNot(contains('J_{0}')));
      expect(out, contains('u_{1}(x)'));
      expect(out, contains(r'\int_{0}^{x}'));
    });

    test('fixes bare J1 subscript and mistaken iterate', () {
      final out = SolutionMath.sanitizeForMathTex(
        r'J1(x) \approx \sqrt{x} + \frac{2}{15} x^{2}',
        notation: u,
        sectionKey: 'y1',
      );
      expect(out, contains('u_{1}(x)'));
      expect(out, isNot(contains(RegExp(r'\bJ1\b'))));
    });
  });

  group('fixWrongAdditiveSqrtForSquaredLhs', () {
    test('merges sqrt with correction inside root (LaTeX and unicode)', () {
      expect(
        SolutionMath.fixWrongAdditiveSqrtForSquaredLhs(
          r'u_1(x) = \sqrt{x} + \frac{4}{15} x^{5/2}',
          'x',
        ),
        r'u_1(x) = \sqrt{x + \frac{4}{15} x^{5/2}}',
      );
      expect(
        SolutionMath.fixWrongAdditiveSqrtForSquaredLhs(
          r'u_1(x) = √ x + (4)/(15) x^{5/2}',
          'x',
        ),
        contains(r'\sqrt{x +'),
      );
      expect(
        SolutionMath.fixWrongAdditiveSqrtForSquaredLhs(
          r'u_1(x) \approx \sqrt{x} + \frac{2}{15} x^{2}',
          'x',
        ),
        contains(r'\approx'),
      );
    });

    test('repairSquaredLhsExactLines fixes line after squared constraint', () {
      final out = SolutionMath.repairSquaredLhsExactLines(
        [
          r'(u_1(x))^2 = x + \frac{4}{15} x^{5/2}',
          r'u_1(x) = \sqrt{x} + \frac{4}{15} x^{5/2}',
        ],
        functionHead: 'u',
        outerVar: 'x',
      );
      expect(out.last, contains(r'\sqrt{x + \frac{4}{15} x^{5/2}}'));
    });
  });

  group('normalizeVolterraStepLine', () {
    test('fixes wrong additive sqrt and missing equals', () {
      final n = VolterraNotation.fromYTerm(
        'u(t)',
        outerVar: 'x',
        fullLhs: r'(u(x))^{2}',
      );
      expect(
        SolutionMath.normalizeVolterraStepLine(
          r'u_1(x) = \sqrt{x} + \frac{4}{15} x^{5/2}',
          sectionKey: 'y1',
          notation: n,
        ),
        r'u_{1}(x) = \sqrt{x + \frac{4}{15} x^{5/2}}',
      );
      expect(
        SolutionMath.normalizeVolterraStepLine(
          r'u_1(x) \sqrt{x} + \frac{2}{15} x^{2}',
          sectionKey: 'y1',
          notation: n,
        ),
        contains(r'\approx'),
      );
    });

    test('rejects leaked API markers', () {
      expect(
        SolutionMath.normalizeVolterraStepLine(
          '##LABEL:Correction term',
          sectionKey: 'y1',
        ),
        isEmpty,
      );
    });
  });

  group('repairLatexForMathTex', () {
    test('braces integral limits', () {
      expect(
        SolutionMath.repairLatexForMathTex(r'\int_0^x (x-t) y_1(t) dt'),
        r'\int_{0}^{x} (x-t) y_{1}(t) dt',
      );
    });

    test('numeric slash becomes frac', () {
      expect(
        SolutionMath.repairLatexForMathTex(r'y_1(x) = 2/6'),
        contains(r'\frac{2}{6}'),
      );
    });

    test('paren slash becomes frac', () {
      expect(
        SolutionMath.repairLatexForMathTex(r'(x^2+1)/(x+1)'),
        contains(r'\frac{(x^{2}+1)}{(x+1)}'),
      );
    });

    test('paren numeric fractions become frac', () {
      // The trailing power term is folded into the numerator so it reads
      // as "4x^(5/2) over 15", not "four fifteenths, times x^(5/2)".
      expect(
        SolutionMath.repairLatexForMathTex(r'y_1(x) = \sqrt{x} + (4)/(15) x^{5/2}'),
        contains(r'\frac{4x^{5/2}}{15}'),
      );
      expect(
        SolutionMath.repairLatexForMathTex(r'y_1(x) = \sqrt{x} + (4)/(15) x^{5/2}'),
        isNot(contains(r'm.group')),
      );
    });

    test('strips template corruption artifacts', () {
      const corrupted = r't^{\frac{${m.group(1)}}{${m.group(2)}}}';
      final repaired = SolutionMath.repairLatexForMathTex(corrupted);
      expect(repaired, isNot(contains('m.group')));
    });

    test('calculator-style fractional exponent renders flat, not stacked', () {
      // `x^(5/2)` must become `x^{5/2}` (a flat fractional power), never
      // `x^{\frac{5}{2}}` (a stacked fraction raised to a power) — and the
      // exponent's `/` must survive intact rather than being merged away
      // by the generic slash-to-frac converters that run later.
      expect(
        SolutionMath.repairLatexForMathTex(r'(4/15)x^(5/2)'),
        r'\frac{4x^{5/2}}{15}',
      );
      expect(
        SolutionMath.repairLatexForMathTex(r'(1/7425)x^(11/2)'),
        r'\frac{x^{11/2}}{7425}',
      );
    });

    test('calculator-style √(...) becomes \\sqrt{...} for any radicand', () {
      // The model sometimes writes a literal `√` followed by a parenthesised
      // group instead of `\sqrt{...}`; Math.tex cannot interpret the former
      // as a radical at all, so it must be converted regardless of how many
      // terms or nested parens the radicand contains.
      expect(
        SolutionMath.repairLatexForMathTex(r'y_3(x) = √(x + (4/15)x^(5/2))'),
        r'y_{3}(x) = \sqrt{x + \frac{4x^{5/2}}{15}}',
      );
    });

    test('nested parens inside an exponent are still balanced correctly',
        () {
      expect(
        SolutionMath.repairLatexForMathTex(r'x^((a+b)/2)'),
        r'x^{(a+b)/2}',
      );
    });

    test('plain integer exponent and division-after-power are unaffected',
        () {
      expect(SolutionMath.repairLatexForMathTex(r'x^10'), r'x^{10}');
      expect(
        SolutionMath.repairLatexForMathTex(r'x^{5/2}'),
        r'x^{5/2}',
      );
    });

    test('bare chained fractional exponent with no grouping at all', () {
      // `x^9/2/9` (two slashes right after `^`, no parens or braces) is
      // how the model sometimes writes intermediate integral-evaluation
      // lines: "x to the 9/2, divided by 9". The first slash pair binds to
      // the exponent; the second is a separate outer division.
      expect(
        SolutionMath.repairLatexForMathTex(r'2x^9/2/9'),
        r'\frac{2x^{9/2}}{9}',
      );
      expect(
        SolutionMath.repairLatexForMathTex(
          r'\frac{1}{180}[x*2x^9/2/9 - 2x^11/2/11]',
        ),
        r'\frac{1}{180}[x*\frac{2x^{9/2}}{9} - \frac{2x^{11/2}}{11}]',
      );
    });

    test(
        'bare integer-power division inside √(...) is not mistaken for a '
        'fractional exponent',
        () {
      // Regression: `convertSlashesToFrac` declines to reach inside an
      // enclosing `\sqrt{...}`, which used to let `x^4/90` fall through to
      // an unguarded fallback pass that merged the "4/90" into the
      // exponent (`x^\frac{4}{90}`, i.e. x to the power 4/90) instead of
      // leaving the division outside the power.
      final repaired =
          SolutionMath.repairLatexForMathTex(r'\sqrt{x + x^4/90}');
      expect(repaired, isNot(contains(r'^\frac')));
      expect(repaired, r'\sqrt{x + x^{4}/90}');
    });
  });

  group('ensureRenderableMathFragment', () {
    test('continuation line gets leading quad', () {
      expect(
        SolutionMath.ensureRenderableMathFragment('= x^{2} + 1'),
        r'\quad = x^{2} + 1',
      );
    });
  });

  group('parseSolutionSections stores raw lines', () {
    test('sanitizes at render time with section key', () {
      final sections = parseSolutionSections(
        const [
          '##SECTION:y1',
          r'y_1(x)=x',
        ],
        unknownArgument: 'x',
      );
      expect(sections.single.steps.single.latex, r'y_1(x)=x');
      final rendered = SolutionMath.sanitizeForMathTex(
        sections.single.steps.single.latex,
        sectionKey: 'y1',
        unknownArgument: 'x',
      );
      expect(rendered, contains('y_{1}(x)'));
    });
  });
}
