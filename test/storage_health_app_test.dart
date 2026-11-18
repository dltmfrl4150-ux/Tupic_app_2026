import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/app/app.dart';
import 'package:tupic/app/locale_controller.dart';
import 'package:tupic/core/utils/locale_preference.dart';
import 'package:tupic/features/home/data/mock_home_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(WidgetTester tester) async {
    final locale = LocaleController();
    await locale.load();
    await locale.setPreference(AppLocalePreference.korean);
    await tester.pumpWidget(
      TupicApp(
        localeController: locale,
        homeRepository: MockHomeRepository(delay: Duration.zero),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('corrupt channel store without backup shows blocked notice',
      (tester) async {
    SharedPreferences.setMockInitialValues({'tupic_user_channels_v1': '{bad'});
    await pumpApp(tester);
    expect(find.byKey(const Key('storage_blocked_banner')), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tupic_user_channels_v1'), '{bad');
  });

  testWidgets('corrupt channel store with backup shows restored notice',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'tupic_user_channels_v1': '{bad',
      'tupic_user_channels_v1_backup': '[]',
    });
    await pumpApp(tester);
    expect(find.byKey(const Key('storage_restored_banner')), findsOneWidget);
    expect(find.byKey(const Key('storage_blocked_banner')), findsNothing);
  });

  testWidgets('healthy storage shows no notice', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    expect(find.byKey(const Key('storage_blocked_banner')), findsNothing);
    expect(find.byKey(const Key('storage_restored_banner')), findsNothing);
  });
}
