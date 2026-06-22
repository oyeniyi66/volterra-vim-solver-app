import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:volterra_vim_solver/result_screen.dart';
import 'package:volterra_vim_solver/solution_worker.dart';
import 'package:volterra_vim_solver/theme/app_theme.dart';
import 'package:volterra_vim_solver/theme_provider.dart';

Future<void> awaitResultScreenReady(WidgetTester tester) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.text('Preparing solution…').evaluate().isEmpty &&
        (find.text('Initial approximation').evaluate().isNotEmpty ||
            find.text('No solution steps').evaluate().isNotEmpty ||
            find.text('Could not prepare solution').evaluate().isNotEmpty)) {
      await tester.pump();
      return;
    }
  }
  fail('ResultScreen did not finish preparing in time');
}

Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for ${finder.description}');
}

Future<void> pumpUntilRevealDone(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    if (find.text('Loading solution…').evaluate().isEmpty) return;
  }
}

Future<void> scrollToSolutionText(WidgetTester tester, String label) async {
  await pumpUntilRevealDone(tester);
  final target = find.text(label);
  if (target.evaluate().isNotEmpty) return;

  final list = find.byKey(const ValueKey('solution_sections_list'));
  final scrollable = find
      .descendant(of: list, matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: scrollable,
  );
}

void main() {
  SolutionWorker.debugRunOnMainIsolate = true;

  testWidgets('ResultScreen shows parsed solution sections', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(initialDarkMode: false),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: ResultScreen(
            isFromHistory: true,
            equation: r'y(x)=\int_0^x (x-t) y(t)\,dt',
            solutionSteps: const [
              '##SECTION:y0',
              r'y_0(x)=0',
              '##SECTION:y1',
              r'y_1(x)=x',
              '##SECTION:ans',
              r'y(x)=\sin(x)',
            ],
          ),
        ),
      ),
    );
    await awaitResultScreenReady(tester);

    expect(find.text('Initial approximation'), findsOneWidget);
    await scrollToSolutionText(tester, 'Final answer');
    expect(find.text('Final answer'), findsOneWidget);
    expect(find.text('No solution steps'), findsNothing);
  });

  testWidgets('ResultScreen renders history blob with embedded newlines', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(initialDarkMode: false),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: ResultScreen(
            isFromHistory: true,
            equation: r'u(x)^2 = x + \int_0^x (x-t)u(t)\,dt',
            solutionSteps: const [
              '##SECTION:y0\nu_0(x)=0\n##SECTION:y1\nu_1(x)=\\sqrt{x}\n'
              '##SECTION:ans\nu(x)=\\sqrt{x}',
            ],
          ),
        ),
      ),
    );
    await awaitResultScreenReady(tester);

    expect(find.text('No solution steps'), findsNothing);
    expect(find.text('Initial approximation'), findsOneWidget);
    await scrollToSolutionText(tester, 'Final answer');
    expect(find.text('Final answer'), findsOneWidget);
  });

  testWidgets('ResultScreen builds many iteration sections', (tester) async {
    final steps = <String>['##SECTION:y0', r'y_0(x)=0'];
    for (var k = 1; k <= 12; k++) {
      steps.add('##SECTION:y$k');
      steps.add(r'y_' '$k' r'(x)=x^' '$k');
    }
    steps.addAll(['##SECTION:ans', r'y(x)=x^{12}']);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(initialDarkMode: false),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: ResultScreen(
            isFromHistory: true,
            equation: r'y(x)=\int_0^x y(t)\,dt',
            solutionSteps: steps,
            requestedIterations: 12,
          ),
        ),
      ),
    );
    await awaitResultScreenReady(tester);

    await scrollToSolutionText(tester, 'Final answer');
    expect(find.text('Final answer'), findsOneWidget);
  });

  testWidgets('ThemeProvider wires into MaterialApp', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(initialDarkMode: false),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(child: Text('Volterra VIM Solver')),
          ),
        ),
      ),
    );

    expect(find.text('Volterra VIM Solver'), findsOneWidget);
  });
}
