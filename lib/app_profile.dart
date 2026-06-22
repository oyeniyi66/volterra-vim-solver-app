/// Developer profile shown on the Welcome screen.
/// Photo: assets/images/profile_photo.png
abstract final class AppProfile {
  static const photoAsset = 'assets/images/profile_photo.png';

  static const fullName = 'Oyeniyi John Ayomide';
  static const matricNo = '21/56EB083';
  static const university = 'University of Ilorin';
  static const department = 'B.Sc. Mathematics';
  static const supervisor = 'Dr. B.M. Yisa';
  static const email = 'oyeniyijohn66@gmail.com';
  static const phone = '09079524493';
  static const academicYear = '2021/2022';
  static const projectTitle = 'Volterra VIM Solver';

  static const bio =
      'Mathematics graduate of the University of Ilorin with a passion for '
      'applied analysis and numerical methods. I developed the Volterra VIM '
      'Solver as my final-year project, a mobile app that solves first and '
      'second kind Volterra integral equations step by step using the '
      'Variational Iteration Method (VIM), with OCR equation scanning for '
      'quick input.';

  static String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
