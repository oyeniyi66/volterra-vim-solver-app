import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'welcome_screen.dart';
import 'theme_provider.dart';
import 'openai_service.dart';
import 'volterra_solver.dart';
import 'app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeProvider = await ThemeProvider.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
        Provider(
          create: (_) => OpenAIService(apiKey: OPENAI_API_KEY),
          dispose: (_, service) => service.dispose(),
        ),
        ProxyProvider<OpenAIService, VolterraSolver>(
          update: (_, openAI, __) => VolterraSolver(openAI: openAI),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    return MaterialApp(
      title: 'Volterra VIM Solver',
      debugShowCheckedModeBanner: false,
      theme: themeProvider.activeTheme,
      themeMode: ThemeMode.light,
      home: const WelcomeScreen(),
    );
  }
}
