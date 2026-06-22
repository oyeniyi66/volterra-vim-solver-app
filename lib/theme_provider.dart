import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode;
  final SharedPreferences? _prefs;

  ThemeProvider({SharedPreferences? prefs, bool? initialDarkMode})
      : _prefs = prefs,
        _isDarkMode = initialDarkMode ?? prefs?.getBool('isDarkMode') ?? false;

  bool get isDarkMode => _isDarkMode;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  /// Single active theme — avoids cross-fade delay when toggling.
  ThemeData get activeTheme => _isDarkMode ? darkTheme : lightTheme;

  ThemeData get lightTheme => AppTheme.light();
  ThemeData get darkTheme => AppTheme.dark();

  ColorScheme get _scheme => activeTheme.colorScheme;

  static Future<ThemeProvider> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ThemeProvider(prefs: prefs);
  }

  /// Updates UI immediately; saves preference in the background.
  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    _persistTheme();
  }

  void setDarkMode(bool value) {
    if (_isDarkMode == value) return;
    _isDarkMode = value;
    notifyListeners();
    _persistTheme();
  }

  void _persistTheme() {
    final prefs = _prefs;
    if (prefs == null) return;
    prefs.setBool('isDarkMode', _isDarkMode);
  }

  Color get backgroundColor => _scheme.surface;
  Color get surfaceColor => _scheme.surfaceContainerLow;
  Color get primaryTextColor => _scheme.onSurface;
  Color get secondaryTextColor => _scheme.onSurfaceVariant;
  Color get subtleTextColor =>
      _scheme.onSurfaceVariant.withValues(alpha: 0.85);
  Color get appBarColor => _scheme.surface;
  Color get appBarForeground => _scheme.onSurface;
  Color get buttonBackground => _scheme.primary;
  Color get buttonForeground => _scheme.onPrimary;
  Color get secondaryButtonBackground => _scheme.surfaceContainerHighest;
  Color get borderColor => _scheme.outlineVariant;
  Color get progressBackground => _scheme.surfaceContainerHighest;
  Color get iconColor => _scheme.onSurfaceVariant;
  Color get accentColor => _scheme.primary;
}
