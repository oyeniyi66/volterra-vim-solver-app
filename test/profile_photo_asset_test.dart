import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:volterra_vim_solver/app_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('profile photo is bundled as a Flutter asset', () async {
    final data = await rootBundle.load(AppProfile.photoAsset);
    expect(data.lengthInBytes, greaterThan(1000));
  });
}
