import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'theme/volterra_ui.dart';
import 'theme_provider.dart';
import 'widgets/readable_math_text.dart';

/// Call this from any screen to open the settings sheet.
/// Close/Got it buttons simply dismiss the dialog — user stays on current screen.
void openSettingsSheet(BuildContext context) {
  final rootNavigator = Navigator.of(context);

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) {
      return Consumer<ThemeProvider>(
        builder: (consumerCtx, theme, _) {
          return Theme(
            data: AppTheme.themeFor(theme.isDarkMode),
            child: Container(
              decoration: BoxDecoration(
                color: theme.surfaceColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: SettingsSheet(rootNavigator: rootNavigator),
            ),
          );
        },
      );
    },
  );
}

/// Settings icon button — drop this into any AppBar's actions or anywhere on screen.
class SettingsIconButton extends StatelessWidget {
  const SettingsIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    return VolterraCircleIconButton(
      icon: Icons.settings_outlined,
      tooltip: 'Settings',
      onPressed: () => openSettingsSheet(context),
    );
  }
}

// ─── Settings Sheet ───────────────────────────────────────────────────────────

class SettingsSheet extends StatelessWidget {
  final NavigatorState rootNavigator;
  const SettingsSheet({super.key, required this.rootNavigator});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.settings, color: theme.primaryTextColor, size: 22),
              const SizedBox(width: 10),
              Text("Settings",
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryTextColor)),
            ],
          ),
          const SizedBox(height: 6),
          Divider(color: theme.borderColor),
          const SizedBox(height: 4),

          _SettingsTile(
            icon: theme.isDarkMode ? Icons.dark_mode : Icons.light_mode,
            title: "Dark Mode",
            subtitle: theme.isDarkMode ? "Currently dark" : "Currently light",
            trailing: _InstantThemeSwitch(
              value: theme.isDarkMode,
              onChanged: (value) =>
                  context.read<ThemeProvider>().setDarkMode(value),
            ),
          ),
          const Divider(height: 1),
          _SettingsTile(
            icon: Icons.help_outline,
            title: "Help",
            subtitle: "How to use the app",
            onTap: () {
              Navigator.of(context).pop();
              _showHelpDialog(context, theme);
            },
          ),
          const Divider(height: 1),
          _SettingsTile(
            icon: Icons.info_outline,
            title: "About",
            subtitle: "App info & version",
            onTap: () {
              Navigator.of(context).pop();
              _showAboutDialog(context, theme);
            },
          ),
          const Divider(height: 1),
          _SettingsTile(
            icon: Icons.menu_book_outlined,
            title: "Equation Guide",
            subtitle: "Supported equation formats",
            onTap: () {
              Navigator.of(context).pop();
              _showEquationGuide(context, theme);
            },
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // Simply pop the dialog — user returns to whatever screen they were on
  void _close(BuildContext dialogCtx) {
    Navigator.of(dialogCtx).pop();
  }

  void _showHelpDialog(BuildContext context, ThemeProvider theme) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        title: Text("How to Use",
            style: TextStyle(
                color: theme.primaryTextColor, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _helpStep(theme, "1", "Tap Start on the home screen."),
              _helpStep(theme, "2",
                  "Enter your Volterra integral equation manually, or use the camera to scan a written equation."),
              _helpStep(theme, "3",
                  "Fill in the equation fields: kernel K(x,t), f(x), limits, and the integration variable."),
              _helpStep(theme, "4",
                  "Tap Preview to review your equation before solving."),
              _helpStep(theme, "5",
                  "Tap Proceed and wait for the solution to be computed using the Variational Iteration Method (VIM)."),
              _helpStep(theme, "6",
                  "View the step-by-step solution. You can copy it to clipboard or restart."),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _close(dialogCtx),
            child: Text("Got it",
                style: TextStyle(
                    color: theme.primaryTextColor,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context, ThemeProvider theme) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        title: Text("About",
            style: TextStyle(
                color: theme.primaryTextColor, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.functions, size: 48, color: theme.iconColor),
            const SizedBox(height: 12),
            Text("Volterra Solver",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: theme.primaryTextColor)),
            const SizedBox(height: 6),
            Text("Version 1.0.0 · Final Year Project",
                style: TextStyle(color: theme.subtleTextColor)),
            const SizedBox(height: 12),
            Text(
              "This app solves linear and non-linear Volterra Integral Equations of the first and second kind using the Variational Iteration Method (VIM), powered by AI.",
              style: TextStyle(color: theme.secondaryTextColor, height: 1.5),
            ),
            const SizedBox(height: 12),
            Text("Supported methods:",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.primaryTextColor)),
            const SizedBox(height: 4),
            Text(
                "• Variational Iteration Method (VIM)\n• Image-to-equation OCR\n• Manual equation input",
                style:
                TextStyle(color: theme.secondaryTextColor, height: 1.6)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _close(dialogCtx),
            child: Text("Close",
                style: TextStyle(
                    color: theme.primaryTextColor,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showEquationGuide(BuildContext context, ThemeProvider theme) {
    Widget mathRow(String label, String equation) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.primaryTextColor)),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.backgroundColor,
                borderRadius: BorderRadius.circular(8),
                border:
                Border.all(color: theme.borderColor.withValues(alpha:0.4)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ReadableMathText(
                  source: equation,
                  fontSize: 17,
                  color: theme.primaryTextColor,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget exampleChip(String text) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: theme.backgroundColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: theme.borderColor.withValues(alpha: 0.4)),
        ),
        child: ReadableMathText(
          source: text,
          fontSize: 15,
          color: theme.primaryTextColor,
        ),
      );
    }

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        title: Text("Equation Guide",
            style: TextStyle(
                color: theme.primaryTextColor, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              mathRow("First Kind",
                  '∫₀ˣ K(x,t) y(t) dt = f(x)'),
              mathRow("Second Kind",
                  'y(x) = f(x) + ∫₀ˣ K(x,t) y(t) dt'),
              Text("Kernel Examples",
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.primaryTextColor)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  'x - t',
                  'e^(x-t)',
                  'sin(x-t)',
                  'x·t',
                  '(x-t)²',
                ].map(exampleChip).toList(),
              ),
              const SizedBox(height: 14),
              Text("y-Term Examples",
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.primaryTextColor)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  'y(t)',
                  'y²(t)',
                  'y(t²)',
                ].map(exampleChip).toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _close(dialogCtx),
            child: Text("Close",
                style: TextStyle(
                    color: theme.primaryTextColor,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _helpStep(ThemeProvider theme, String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: theme.primaryTextColor,
            child: Text(number,
                style: TextStyle(
                    fontSize: 11,
                    color: theme.backgroundColor,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      color: theme.secondaryTextColor, height: 1.5))),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final scheme = Theme.of(context).colorScheme;
    final accent = _iconAccent(icon, scheme);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: accent.withValues(alpha: 0.1),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Icon(icon, color: accent, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: theme.primaryTextColor,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: theme.subtleTextColor, fontSize: 12),
      ),
      trailing: trailing ??
          Icon(Icons.chevron_right, color: theme.subtleTextColor, size: 20),
      onTap: onTap,
    );
  }

  static Color _iconAccent(IconData icon, ColorScheme scheme) {
    if (icon == Icons.dark_mode || icon == Icons.light_mode) {
      return VolterraUi.teal;
    }
    if (icon == Icons.help_outline) return const Color(0xFF60A5FA);
    if (icon == Icons.menu_book_outlined) return VolterraUi.teal;
    if (icon == Icons.info_outline) return VolterraUi.coral;
    return scheme.primary;
  }
}

/// Theme toggle with no thumb-slide delay — updates as soon as [value] changes.
class _InstantThemeSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _InstantThemeSwitch({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const trackW = 48.0;
    const trackH = 28.0;
    const thumb = 22.0;
    final onColor = VolterraUi.isDark(context)
        ? VolterraUi.tealDark
        : VolterraUi.tealDim;

    return GestureDetector(
      onTap: () => onChanged(!value),
      child: SizedBox(
        width: trackW,
        height: trackH,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: Duration.zero,
              width: trackW,
              height: trackH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(trackH / 2),
                color: value
                    ? onColor.withValues(alpha: 0.35)
                    : scheme.surfaceContainerHighest,
                border: Border.all(
                  color: value ? onColor : VolterraUi.strokeBorder(context),
                  width: 1,
                ),
              ),
            ),
            AnimatedAlign(
              duration: Duration.zero,
              alignment:
                  value ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Container(
                  width: thumb,
                  height: thumb,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? onColor : scheme.onSurfaceVariant,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}