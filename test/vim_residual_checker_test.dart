import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/equation_utils.dart';
import 'package:volterra_vim_solver/vim_residual_checker.dart';

void main() {
  group('VimResidualChecker — second kind', () {
    // y(x) = x + ∫_0^x y(t) dt
    // y0=x; y1=x+∫y0(t)dt=x+x²/2; y2=x+∫y1(t)dt=x+x²/2+x³/6
    final input = EquationInput.fromRaw(
      'y(x) = x + ∫_0^x y(t) dt',
      iterationCount: 2,
    );

    test('accepts a correct chain of iterates', () {
      final steps = [
        '##SECTION:y0',
        'y_0(x) = x',
        '##SECTION:y1',
        'y_1(x) = x + x^2/2',
        '##SECTION:y2',
        'y_2(x) = x + x^2/2 + x^3/6',
        '##SECTION:ans',
        'y(x) = x + x^2/2 + x^3/6',
      ];
      expect(VimResidualChecker.check(steps, input).hasIssue, isFalse);
    });

    test('flags a wrong later iterate even when earlier ones are right', () {
      final steps = [
        '##SECTION:y0',
        'y_0(x) = x',
        '##SECTION:y1',
        'y_1(x) = x + x^2/2',
        '##SECTION:y2',
        'y_2(x) = x + x^2/2 + x^3/3', // wrong: should be x^3/6
        '##SECTION:ans',
        'y(x) = x + x^2/2 + x^3/3',
      ];
      final result = VimResidualChecker.check(steps, input);
      expect(result.hasIssue, isTrue);
      expect(result.feedback, contains('y_2'));
    });

    test('flags a wrong y1 even though y0 is correct', () {
      final steps = [
        '##SECTION:y0',
        'y_0(x) = x',
        '##SECTION:y1',
        'y_1(x) = x + x^2', // wrong: should be x + x^2/2
        '##SECTION:ans',
        'y(x) = x + x^2',
      ];
      final input1 = EquationInput.fromRaw(
        'y(x) = x + ∫_0^x y(t) dt',
        iterationCount: 1,
      );
      final result = VimResidualChecker.check(steps, input1);
      expect(result.hasIssue, isTrue);
      expect(result.feedback, contains('y_1'));
    });
  });

  group('VimResidualChecker — tiny high-order coefficient errors', () {
    // u(x) = x^3 + ∫_0^x (x-t)^2 u(t) dt — a real case where a later iterate's
    // wrong coefficient is on a high power (x^12) with a tiny magnitude
    // (~1e-7), so it barely moves the accumulated total at any sample point.
    // Comparing whole totals (old behavior) missed this; comparing the new
    // term's own size against itself must still catch it.
    final input = EquationInput.fromRaw(
      'u(x) = x^3 + ∫_0^x (x-t)^2 u(t) dt',
      iterationCount: 3,
    );
    const u0 = 'u_0(x) = x^3';
    const u1 = 'u_1(x) = x^3 + (1/60)x^6';
    const u2 = 'u_2(x) = x^3 + (1/60)x^6 + (1/15120)x^9';

    test('accepts the correct (tiny, positive) x^12 coefficient', () {
      final steps = [
        '##SECTION:y0', u0,
        '##SECTION:y1', u1,
        '##SECTION:y2', u2,
        '##SECTION:y3', 'u_3(x) = x^3 + (1/60)x^6 + (1/15120)x^9 + (1/9979200)x^12',
        '##SECTION:ans', 'u(x) = x^3 + (1/60)x^6 + (1/15120)x^9 + (1/9979200)x^12',
      ];
      expect(VimResidualChecker.check(steps, input).hasIssue, isFalse);
    });

    test('flags a wrong sign/magnitude on a tiny high-order coefficient', () {
      final steps = [
        '##SECTION:y0', u0,
        '##SECTION:y1', u1,
        '##SECTION:y2', u2,
        '##SECTION:y3', 'u_3(x) = x^3 + (1/60)x^6 + (1/15120)x^9 - (1/1995840)x^12',
        '##SECTION:ans', 'u(x) = x^3 + (1/60)x^6 + (1/15120)x^9 - (1/1995840)x^12',
      ];
      final result = VimResidualChecker.check(steps, input);
      expect(result.hasIssue, isTrue);
      expect(result.feedback, contains('u_3'));
    });
  });

  group('VimResidualChecker — first kind', () {
    // ∫_0^x y(t) dt = x  → y0=0; y1=x; y2=2x-x²/2
    final input = EquationInput.fromRaw(
      '∫_0^x y(t) dt = x',
      iterationCount: 2,
    );

    test('accepts a correct first-kind residual chain', () {
      final steps = [
        '##SECTION:y0',
        'y_0(x) = 0',
        '##SECTION:y1',
        'y_1(x) = x',
        '##SECTION:y2',
        'y_2(x) = 2x - x^2/2',
        '##SECTION:ans',
        'y(x) = 2x - x^2/2',
      ];
      expect(VimResidualChecker.check(steps, input).hasIssue, isFalse);
    });

    test('flags a wrong first-kind iterate', () {
      final steps = [
        '##SECTION:y0',
        'y_0(x) = 0',
        '##SECTION:y1',
        'y_1(x) = x',
        '##SECTION:y2',
        'y_2(x) = x - x^2/2', // wrong: should be 2x - x^2/2
        '##SECTION:ans',
        'y(x) = x - x^2/2',
      ];
      expect(VimResidualChecker.check(steps, input).hasIssue, isTrue);
    });
  });
}
