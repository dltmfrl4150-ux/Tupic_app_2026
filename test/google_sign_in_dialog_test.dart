import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/app/app.dart';
import 'package:tupic/app/locale_controller.dart';
import 'package:tupic/core/utils/locale_preference.dart';
import 'package:tupic/features/auth/presentation/auth_controller.dart';
import 'package:tupic/features/auth/presentation/google_sign_in_dialog.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/features/home/data/mock_home_repository.dart';
import 'package:tupic/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<LocaleController> readyLocale() async {
    final controller = LocaleController();
    await controller.load();
    await controller.setPreference(AppLocalePreference.korean);
    return controller;
  }

  Future<void> pumpFrames(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('guest play shows Google sign-in dialog with cancel', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final locale = await readyLocale();
    final auth = AuthController(firebaseReady: false);

    await tester.pumpWidget(
      TupicApp(
        localeController: locale,
        firebaseReady: false,
        authController: auth,
        homeRepository: MockHomeRepository(delay: Duration.zero),
        channelRepository: LocalChannelRepository(),
      ),
    );
    await pumpFrames(tester);

    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    final future = ensureSignedIn(nav.context);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('로그인이 필요합니다'), findsOneWidget);
    expect(find.text('Google로 계속하기'), findsOneWidget);
    expect(find.byKey(const Key('google_sign_in_dialog_cancel')), findsOneWidget);

    await tester.tap(find.byKey(const Key('google_sign_in_dialog_cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(await future, isFalse);
    expect(auth.isSignedIn, isFalse);
  });

  testWidgets('signed-in ensureSignedIn skips dialog', (tester) async {
    final locale = await readyLocale();
    final auth = AuthController(firebaseReady: false);
    auth.debugEmulateSignedIn(uid: 'test-uid', displayName: 'Tester');

    await tester.pumpWidget(
      TupicApp(
        localeController: locale,
        firebaseReady: false,
        authController: auth,
        homeRepository: MockHomeRepository(delay: Duration.zero),
        channelRepository: LocalChannelRepository(),
      ),
    );
    await pumpFrames(tester);

    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    final ok = await ensureSignedIn(nav.context);
    await tester.pump();

    expect(ok, isTrue);
    expect(find.text('로그인이 필요합니다'), findsNothing);
  });

  test('auth signOut does not clear local channel prefs key', () async {
    SharedPreferences.setMockInitialValues({
      'tupic_user_channels_v1': '[{"id":"c1"}]',
    });
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tupic_user_channels_v1'), isNotNull);

    final auth = AuthController(firebaseReady: false);
    auth.debugEmulateSignedIn(uid: 'u1');
    await auth.signOut();
    auth.debugClearEmulatedSignIn();

    expect(prefs.getString('tupic_user_channels_v1'), '[{"id":"c1"}]');
  });

  testWidgets('dialog matches l10n continue and cancel only', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = AuthController(firebaseReady: false);

    // AuthScope must wrap MaterialApp so the dialog route can find it.
    await tester.pumpWidget(
      AuthScope(
        controller: auth,
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: ElevatedButton(
                  onPressed: () => showGoogleSignInDialog(context),
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Google로 계속하기'), findsOneWidget);
    expect(find.text('취소'), findsOneWidget);
    expect(find.textContaining('Apple'), findsNothing);
    expect(find.textContaining('Kakao'), findsNothing);
    expect(find.textContaining('카카오'), findsNothing);
  });
}
