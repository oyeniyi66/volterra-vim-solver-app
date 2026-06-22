import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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

void main() {
  SolutionWorker.debugRunOnMainIsolate = true;

  testWidgets('fig 4.5 result', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;

    const rootKey = ValueKey('root');
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(initialDarkMode: false),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: RepaintBoundary(
            key: rootKey,
            child: ResultScreen(
              isFromHistory: true,
              equation: r'y(x) = x + \int_0^x y(t) dt',
              requestedIterations: 3,
              solutionSteps: const [
                '##SECTION:y0',
                r'y_0(x)=0',
                '##SECTION:y1',
                r'y_1(x)=x + x^2/2',
                '##SECTION:ans',
                r'y(x)=x + x^2/2',
              ],
            ),
          ),
        ),
      ),
    );
    await awaitResultScreenReady(tester);

    tester.binding.schedulingStrategy =
        ({int priority = 0, required SchedulerBinding scheduler}) => false;
    await tester.pump();

    const fileName = 'fig_4_5_result.png';
    await expectLater(
      find.byKey(rootKey),
      matchesGoldenFile('goldens/$fileName'),
    );

    final src = File('test/goldens/$fileName');
    final dst = File('project/figures/$fileName');
    await dst.parent.create(recursive: true);
    await src.copy(dst.path);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
