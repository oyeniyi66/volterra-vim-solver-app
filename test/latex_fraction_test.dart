import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';

void main() {
  group('LatexUtils.convertSlashesToFrac', () {
    test('plain fraction a/b', () {
      expect(
        LatexUtils.convertSlashesToFrac('a/b'),
        r'\frac{a}{b}',
      );
    });

    test('derivative dy(t)/dt', () {
      expect(
        LatexUtils.convertSlashesToFrac('dy(t)/dt'),
        r'\frac{dy(t)}{dt}',
      );
    });

    test('dx/dt', () {
      expect(
        LatexUtils.convertSlashesToFrac('dx/dt'),
        r'\frac{dx}{dt}',
      );
    });

    test('parenthesized numerator (a+b)/c', () {
      expect(
        LatexUtils.convertSlashesToFrac('(a+b)/c'),
        r'\frac{(a+b)}{c}',
      );
    });

    test('nested 1/2/x', () {
      final out = LatexUtils.convertSlashesToFrac('1/2/x');
      expect(out, r'\frac{1}{\frac{2}{x}}');
    });

    test('skips when already frac', () {
      const s = r'\frac{1}{2}';
      expect(LatexUtils.convertSlashesToFrac(s), s);
    });

    test('exponent coefficient x^{6}/60 becomes a stacked fraction', () {
      // This is the most common shape VIM output produces (a coefficient
      // on a power term). Previously a guard meant to stop "x^(6)/(60)"
      // from being misread as the fractional exponent "x^(6/60)" blocked
      // ALL exponent-then-slash patterns from ever becoming \frac{}{},
      // so this rendered as flat inline text instead of a stacked
      // fraction even though it's unambiguous.
      expect(
        LatexUtils.convertSlashesToFrac(r'x^{6}/60'),
        r'\frac{x^{6}}{60}',
      );
    });

    test('parenthesized base exponent (x-t)^{2}/15 keeps the base', () {
      expect(
        LatexUtils.convertSlashesToFrac(r'(x-t)^{2}/15'),
        r'\frac{(x-t)^{2}}{15}',
      );
    });
  });

  group('EquationBuilder.buildLatex', () {
    test('fx with slash becomes frac in preview latex', () {
      final out = EquationBuilder.buildLatex(
        fx: 'x^2',
        kernel: '1',
        yTermFirstKind: '',
        yTermSecondKind: 'y(t)',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
      );
      expect(out, isNot(contains('y(t)/')));
    });

    test('slash in fx term', () {
      final out = EquationBuilder.buildLatex(
        fx: 'dy(t)/dt',
        kernel: 'x-t',
        yTermFirstKind: '',
        yTermSecondKind: 'y(t)',
        lowerLimit: '0',
        upperLimit: 'x',
        integrationVar: 't',
      );
      expect(out, contains(r'\frac{dy(t)}{dt}'));
    });
  });
}
