import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_profile.dart';
import 'profile_bio_style.dart';
import 'theme/app_theme.dart';
import 'theme/volterra_ui.dart';
import 'theme_provider.dart';

const _profilePhotoHeroTag = 'profile-photo-hero';

/// Opens a half-screen About Me profile sheet.
void openProfileSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return Consumer<ThemeProvider>(
        builder: (_, theme, __) {
          return Theme(
            data: AppTheme.themeFor(theme.isDarkMode),
            child: const _ProfileSheet(),
          );
        },
      );
    },
  );
}

/// Centered profile photo preview.
void openProfilePhotoViewer(BuildContext context) {
  showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Close profile photo',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondaryAnimation) {
      return const _ProfilePhotoViewer();
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      );
    },
  );
}

class ProfileIconButton extends StatelessWidget {
  const ProfileIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    return VolterraCircleIconButton(
      icon: Icons.person_outline_rounded,
      tooltip: 'Profile',
      onPressed: () => openProfileSheet(context),
    );
  }
}

class _ProfilePhotoViewer extends StatelessWidget {
  const _ProfilePhotoViewer();

  void _close(BuildContext context) => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final photoHeight = size.height * 0.40;
    final photoWidth = photoHeight * 0.82;

    return Material(
      color: Colors.transparent,
      child: GestureDetector(
        onTap: () => _close(context),
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: Hero(
              tag: _profilePhotoHeroTag,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: photoWidth,
                    height: photoHeight,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white24, width: 1.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black45,
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.asset(
                        AppProfile.photoAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => ColoredBox(
                          color: Colors.black26,
                          child: Center(
                            child: Text(
                              AppProfile.initials,
                              style: GoogleFonts.playfairDisplay(
                                fontSize: photoHeight * 0.22,
                                fontWeight: FontWeight.w600,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: Material(
                      color: Colors.black87,
                      elevation: 4,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _close(context),
                        customBorder: const CircleBorder(),
                        child: const Padding(
                          padding: EdgeInsets.all(7),
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet();

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  ProfileBioStyle _bioStyle = ProfileBioStyle.lora;

  @override
  void initState() {
    super.initState();
    _loadBioStyle();
  }

  Future<void> _loadBioStyle() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _bioStyle = ProfileBioStyle.fromIndex(
        prefs.getInt(ProfileBioStyle.prefKey) ?? 0,
      );
    });
  }

  Future<void> _selectBioStyle(ProfileBioStyle style) async {
    setState(() => _bioStyle = style);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(ProfileBioStyle.prefKey, style.index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final scheme = Theme.of(context).colorScheme;
    final accent = VolterraUi.isDark(context)
        ? VolterraUi.tealDark
        : VolterraUi.tealDim;
    final height = MediaQuery.sizeOf(context).height * 0.55;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: theme.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: VolterraUi.strokeBorder(context)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  _ProfileHeader(theme: theme),
                  const SizedBox(height: 20),
                  _InfoTile(
                    icon: Icons.badge_outlined,
                    label: 'Matric No.',
                    value: AppProfile.matricNo,
                  ),
                  _InfoTile(
                    icon: Icons.school_outlined,
                    label: 'University',
                    value: AppProfile.university,
                  ),
                  _InfoTile(
                    icon: Icons.apartment_outlined,
                    label: 'Department',
                    value: AppProfile.department,
                  ),
                  _InfoTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'Session',
                    value: AppProfile.academicYear,
                  ),
                  _InfoTile(
                    icon: Icons.person_pin_outlined,
                    label: 'Supervisor',
                    value: AppProfile.supervisor,
                  ),
                  _InfoTile(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: AppProfile.email,
                    onTap: () => _copy(context, AppProfile.email),
                  ),
                  _InfoTile(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: AppProfile.phone,
                    onTap: () => _copy(context, AppProfile.phone),
                  ),
                  const SizedBox(height: 12),
                  Text('About Me', style: _bioStyle.headingStyle(accent)),
                  const SizedBox(height: 10),
                  Text(
                    AppProfile.bio,
                    style: _bioStyle.bodyStyle(theme.secondaryTextColor),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Text style',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: theme.subtleTextColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _BioStylePicker(
                    selected: _bioStyle,
                    onSelected: _selectBioStyle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied: $text')),
    );
  }
}

class _BioStylePicker extends StatelessWidget {
  final ProfileBioStyle selected;
  final ValueChanged<ProfileBioStyle> onSelected;

  const _BioStylePicker({
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final accent = VolterraUi.isDark(context)
        ? VolterraUi.tealDark
        : VolterraUi.tealDim;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final style in ProfileBioStyle.values)
          Material(
            color: selected == style
                ? accent.withValues(alpha: 0.14)
                : VolterraUi.fieldFill(context),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => onSelected(style),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected == style
                        ? accent
                        : VolterraUi.strokeBorder(context)
                            .withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      style.shortLabel,
                      style: style.bodyStyle(theme.primaryTextColor).copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                    ),
                    Text(
                      style.description,
                      style: TextStyle(
                        fontSize: 10,
                        color: theme.subtleTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final ThemeProvider theme;

  const _ProfileHeader({required this.theme});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = VolterraUi.isDark(context)
        ? VolterraUi.tealDark
        : VolterraUi.tealDim;

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => openProfilePhotoViewer(context),
            customBorder: const CircleBorder(),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: VolterraUi.lightHeroGradient,
              ),
              child: CircleAvatar(
                radius: 52,
                backgroundColor: scheme.surfaceContainerHighest,
                child: Hero(
                  tag: _profilePhotoHeroTag,
                  child: ClipOval(
                    child: Image.asset(
                      AppProfile.photoAsset,
                      width: 104,
                      height: 104,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 104,
                        height: 104,
                        color: accent.withValues(alpha: 0.15),
                        alignment: Alignment.center,
                        child: Text(
                          AppProfile.initials,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 36,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tap photo to preview',
          style: TextStyle(
            fontSize: 11,
            color: theme.subtleTextColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          AppProfile.fullName,
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: theme.primaryTextColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppProfile.projectTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: accent,
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final scheme = Theme.of(context).colorScheme;
    final accent = VolterraUi.isDark(context)
        ? VolterraUi.tealDark
        : VolterraUi.tealDim;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: VolterraUi.fieldFill(context),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: VolterraUi.strokeBorder(context).withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: theme.subtleTextColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: theme.primaryTextColor,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right, color: scheme.outline, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
