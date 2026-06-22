import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:volterra_vim_solver/theme/app_theme.dart';
import 'package:volterra_vim_solver/theme_provider.dart';
import 'package:volterra_vim_solver/welcome_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fig 4.1 welcome', (tester) async {
    tester.binding.schedulingStrategy =
        ({int priority = 0, required SchedulerBinding scheduler}) => false;
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(initialDarkMode: false),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const RepaintBoundary(
            key: ValueKey('root'),
            child: WelcomeScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    const fileName = 'fig_4_1_welcome.png';
    await expectLater(
      find.byKey(const ValueKey('root')),
      matchesGoldenFile('goldens/$fileName'),
    );

    final src = File('test/goldens/$fileName');
    final dst = File('project/figures/$fileName');
    await dst.parent.create(recursive: true);
    await src.copy(dst.path);
  });
}
