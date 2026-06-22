import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography presets for the profile About Me section.
enum ProfileBioStyle {
  lora('Lora', 'Soft & elegant'),
  sourceSerif('Source Serif', 'Academic'),
  dmSerif('DM Serif', 'Editorial'),
  crimson('Crimson', 'Literary');

  const ProfileBioStyle(this.shortLabel, this.description);

  final String shortLabel;
  final String description;

  static const prefKey = 'profile_bio_style';

  static ProfileBioStyle fromIndex(int index) {
    if (index < 0 || index >= values.length) return ProfileBioStyle.lora;
    return values[index];
  }

  TextStyle bodyStyle(Color color) {
    const height = 1.65;
    return switch (this) {
      ProfileBioStyle.lora => GoogleFonts.lora(
          fontSize: 15,
          height: height,
          fontWeight: FontWeight.w400,
          color: color,
        ),
      ProfileBioStyle.sourceSerif => GoogleFonts.sourceSerif4(
          fontSize: 15,
          height: height,
          fontWeight: FontWeight.w400,
          color: color,
        ),
      ProfileBioStyle.dmSerif => GoogleFonts.dmSerifText(
          fontSize: 16,
          height: height,
          fontWeight: FontWeight.w400,
          color: color,
        ),
      ProfileBioStyle.crimson => GoogleFonts.crimsonText(
          fontSize: 16,
          height: height,
          fontWeight: FontWeight.w400,
          color: color,
        ),
    };
  }

  TextStyle headingStyle(Color accent) {
    return switch (this) {
      ProfileBioStyle.lora => GoogleFonts.lora(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: accent,
        ),
      ProfileBioStyle.sourceSerif => GoogleFonts.sourceSerif4(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.15,
          color: accent,
        ),
      ProfileBioStyle.dmSerif => GoogleFonts.dmSerifText(
          fontSize: 19,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.1,
          color: accent,
        ),
      ProfileBioStyle.crimson => GoogleFonts.crimsonText(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
          color: accent,
        ),
    };
  }
}
