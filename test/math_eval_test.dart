import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/math_eval.dart';

void main() {
  group('MathExpr', () {
    test('plain arithmetic with implicit multiplication', () {
      expect(MathExpr.parse('2x+3').evaluate({'x': 5}), 13);
      expect(MathExpr.parse('(2/15)x^6').evaluate({'x': 2}), closeTo(2 / 15 * 64, 1e-9));
    });

    test('unicode superscripts and minus', () {
      expect(MathExpr.parse('x²+x³').evaluate({'x': 2}), 4 + 8);
      expect(MathExpr.parse('x−1').evaluate({'x': 5}), 4);
    });

    test('sqrt symbol and function form', () {
      expect(MathExpr.parse('√(x+2)').evaluate({'x': 7}), 3);
      expect(MathExpr.parse('sqrt(x)').evaluate({'x': 9}), 3);
    });

    test('fractions and kernel-style two-variable expressions', () {
      expect(MathExpr.parse('(x-t)^2').evaluate({'x': 5, 't': 2}), 9);
      expect(MathExpr.parse('3/2 x - 1/3'.replaceAll(' ', '')).evaluate({'x': 2}), 3 - 1 / 3);
    });

    test('unsupported function throws instead of silently misparsing', () {
      expect(() => MathExpr.parse('foo(x)').evaluate({'x': 1}), throwsA(isA<MathEvalException>()));
    });

    test('unknown variable throws', () {
      expect(() => MathExpr.parse('x+y').evaluate({'x': 1}), throwsA(isA<MathEvalException>()));
    });
  });
}
