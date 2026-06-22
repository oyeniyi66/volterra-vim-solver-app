import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:volterra_vim_solver/countdown_screen.dart';
import 'package:volterra_vim_solver/equation_utils.dart';
import 'package:volterra_vim_solver/openai_service.dart';
import 'package:volterra_vim_solver/theme/app_theme.dart';
import 'package:volterra_vim_solver/theme_provider.dart';
import 'package:volterra_vim_solver/volterra_solver.dart';

void main() {
  const sampleEq = r'y(x) = x + \int_0^x y(t) dt';

  testWidgets('fig 4.4 countdown', (tester) async {
    tester.binding.schedulingStrategy =
        ({int priority = 0, required SchedulerBinding scheduler}) => false;
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;

    final input = EquationInput.fromRaw(sampleEq, iterationCount: 3);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(initialDarkMode: false),
          ),
          Provider<VolterraSolver>.value(value: _HangVolterraSolver()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: RepaintBoundary(
            key: const ValueKey('root'),
            child: CountdownScreen(
              question: input.buildBackend(),
              isFirstKind: input.isFirstKind,
              equationInput: input,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    const fileName = 'fig_4_4_countdown.png';
    await expectLater(
      find.byKey(const ValueKey('root')),
      matchesGoldenFile('goldens/$fileName'),
    );
    await _copyToThesis(fileName);
  });
}

Future<void> _copyToThesis(String fileName) async {
  final src = File('test/goldens/$fileName');
  final dst = File('project/figures/$fileName');
  await dst.parent.create(recursive: true);
  await src.copy(dst.path);
}

class _HangVolterraSolver extends VolterraSolver {
  _HangVolterraSolver() : super(openAI: OpenAIService(apiKey: 'test-key'));

  @override
  Future<List<String>> solveInput(EquationInput input) {
    return Completer<List<String>>().future;
  }

  @override
  Future<List<String>> solve(
    String backendEquation, {
    bool? isFirstKind,
    int iterationCount = EquationInput.defaultIterations,
  }) {
    return Completer<List<String>>().future;
  }
}
