import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';
import 'package:volterra_vim_solver/solution_parser.dart';
import 'package:volterra_vim_solver/volterra_notation.dart';

void main() {
  group('expandRawSolutionLines', () {
    test('splits embedded newlines for older history entries', () {
      final lines = expandRawSolutionLines(const [
        '##SECTION:y0\ny_0(x)=0\n##SECTION:y1\ny_1(x)=x',
      ]);
      expect(lines.length, greaterThanOrEqualTo(4));
      expect(lines.any((l) => l.contains('##SECTION:y1')), isTrue);
    });
  });

  group('parseSolutionSections', () {
    test('keeps math that appears before first ##SECTION', () {
      final sections = parseSolutionSections([
        'y_0(x)=0',
        '##SECTION:y1',
        '##LABEL:Integrate',
        'y_1(x)=x^2',
        '##SECTION:ans',
        '##LABEL:Final Answer',
        'y(x)=x^2',
      ]);
      expect(sections.length, greaterThanOrEqualTo(2));
      expect(sections.first.sectionKey, 'y0');
      expect(sections.first.steps.first.latex, contains('y_0'));
    });

    test('orders sections y0 → y1 → ans even if API sends ans first', () {
      final sections = parseSolutionSections([
        '##SECTION:ans',
        'y(x)=1',
        '##SECTION:y0',
        'y_0(x)=0',
        '##SECTION:y1',
        'y_1(x)=1',
      ]);
      expect(sections.map((s) => s.sectionKey).toList(),
          ['y0', 'y1', 'ans']);
    });

    test('iteration title uses section key y_k', () {
      final sections = parseSolutionSections([
        '##SECTION:y5',
        'y_5(x)=x',
      ]);
      expect(sections.single.title, 'Iteration  y₅(x)');
    });

    test('titleFor uses user iterate symbol u', () {
      final sections = parseSolutionSections([
        '##SECTION:y1',
        'u_1(x)=x',
      ]);
      final n = VolterraNotation.fromYTerm('u(t)', outerVar: 'x');
      expect(sections.single.titleFor(notation: n), 'Iteration  u₁(x)');
    });

    test('y0 section stays initial even if y_1 appears', () {
      final sections = parseSolutionSections([
        '##SECTION:y0',
        'y_0(x)=0',
        'y_1(x)=x',
      ]);
      expect(sections.single.title, 'Initial approximation');
    });

    test('trimSectionsToIterationCount drops y4 when user asked for 3', () {
      final sections = parseSolutionSections([
        '##SECTION:y0',
        'y_0(x)=0',
        '##SECTION:y1',
        'y_1(x)=x',
        '##SECTION:y4',
        'y_4(x)=x',
        '##SECTION:ans',
        'y(x)=x',
      ]);
      final trimmed = trimSectionsToIterationCount(sections, 3);
      expect(trimmed.any((s) => s.sectionKey == 'y4'), isFalse);
      expect(trimmed.any((s) => s.sectionKey == 'y1'), isTrue);
      expect(trimmed.any((s) => s.sectionKey == 'ans'), isTrue);
    });

    test('merges continuation lines starting with =', () {
      final sections = parseSolutionSections([
        '##SECTION:y1',
        'y_1(x)=0',
        '= x^2',
      ]);
      expect(sections.single.steps.single.latex, contains('x^2'));
    });

    test('keeps all distinct integral and iterate lines in one section', () {
      final sections = parseSolutionSections(
        [
          '##SECTION:y1',
          r'J_0(x) = \int_{0}^{x} (x-t) \sqrt{t} \, dt',
          r'\int_{0}^{x} (x-t) \sqrt{t} \, dt = \frac{4}{15} x^{5/2}',
          r'(u_1(x))^2 = x + \frac{4}{15} x^{5/2}',
          r'u_1(x) = \sqrt{x + \frac{4}{15} x^{5/2}}',
          r'u_1(x) \approx \sqrt{x} + \frac{2}{15} x^{2}',
        ],
        notation: VolterraNotation.fromYTerm(
          'u(t)',
          outerVar: 'x',
          fullLhs: r'(u(x))^{2}',
        ),
      );
      expect(sections, hasLength(1));
      expect(sections.first.steps.length, greaterThanOrEqualTo(4));
    });
  });

  group('iterate handoff', () {
    final input = EquationInput.fromRaw(r'∫_0^x (x-t) y(t) dt = x');

    test('iterateResultLine skips y_k(x)=t and picks final Result', () {
      final raw = [
        '##SECTION:y2',
        'R_1(x) = ∫_0^x (x-t) y_1(t) dt - x',
        'y_2(x) = t',
        '##LABEL:Result',
        'y_2(x) = 2x - (1/6)x^3',
      ];
      expect(
        iterateResultLine(raw, 'y2', input),
        'y_2(x) = 2x - (1/6)x^3',
      );
    });

    test('iterateForInnerVariable rewrites outer to inner', () {
      expect(
        iterateForInnerVariable('y_2(x) = 2x - (1/6)x^3', input),
        'y_2(t) = 2t - (1/6)t^3',
      );
    });

    test('iterateContextForNextStep includes inner substitution line', () {
      final raw = [
        '##SECTION:y2',
        '##LABEL:Result',
        'y_2(x) = 2x - (1/6)x^3',
      ];
      final ctx = iterateContextForNextStep(raw, 'y2', input)!;
      expect(ctx, contains('y_2(x) = 2x - (1/6)x^3'));
      expect(ctx, contains('y_2(t) = 2t - (1/6)t^3'));
      expect(ctx, contains('INSIDE ∫'));
    });

    test('buildAnsLinesFromIterateResult copies last iterate RHS', () {
      final input = EquationInput.fromRaw(r'∫_0^x (x-t)y(t) dt = x');
      final lines = buildAnsLinesFromIterateResult(
        input,
        'y_3(x) = 2x - (1/6)x^3',
      );
      expect(lines.first, '##SECTION:ans');
      expect(lines.last, 'y(x) = 2x - (1/6)x^3');
    });
  });
}
