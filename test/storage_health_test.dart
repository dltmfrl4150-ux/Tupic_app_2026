import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/core/storage/storage_health.dart';
import 'package:tupic/core/widgets/storage_health_banner.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/features/content/data/local_content_repository.dart';
import 'package:tupic/l10n/app_localizations.dart';

Widget _host(StorageHealth health, {Locale locale = const Locale('ko')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(
      body: StorageHealthScope(
        health: health,
        child: const StorageHealthBanner(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('repositories report to StorageHealth', () {
    test('channel restore is reported as restored', () async {
      SharedPreferences.setMockInitialValues({
        'tupic_user_channels_v1': '{bad',
        channelsBackupKey: '[]',
      });
      final health = StorageHealth();
      final repo = LocalChannelRepository(
        prefs: await SharedPreferences.getInstance(),
        storageHealth: health,
      );
      await repo.getChannels();
      expect(health.hasRestored, isTrue);
      expect(health.hasBlocked, isFalse);
    });

    test('unrecoverable content store is reported as blocked', () async {
      SharedPreferences.setMockInitialValues({videosKey: '{bad'});
      final health = StorageHealth();
      final repo = LocalContentRepository(
        prefs: await SharedPreferences.getInstance(),
        storageHealth: health,
      );
      await repo.getVideos();
      expect(health.hasBlocked, isTrue);
      expect(health.blockedKeys, {videosKey});
    });

    test('blocked state clears when the store reads cleanly again', () async {
      SharedPreferences.setMockInitialValues({
        'tupic_user_channels_v1': '{bad',
      });
      final prefs = await SharedPreferences.getInstance();
      final health = StorageHealth();
      final repo = LocalChannelRepository(prefs: prefs, storageHealth: health);
      await repo.getChannels();
      expect(health.hasBlocked, isTrue);

      await prefs.setString('tupic_user_channels_v1', '[]');
      await repo.getChannels();
      expect(health.hasBlocked, isFalse);
    });

    test('healthy stores report nothing', () async {
      SharedPreferences.setMockInitialValues({});
      final health = StorageHealth();
      var notified = 0;
      health.addListener(() => notified++);
      final prefs = await SharedPreferences.getInstance();
      await LocalChannelRepository(
        prefs: prefs,
        storageHealth: health,
      ).getChannels();
      await LocalContentRepository(
        prefs: prefs,
        storageHealth: health,
      ).getSources();
      expect(health.hasRestored || health.hasBlocked, isFalse);
      expect(notified, 0);
    });
  });

  group('StorageHealthBanner', () {
    testWidgets('hidden when storage is healthy', (tester) async {
      await tester.pumpWidget(_host(StorageHealth()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('storage_blocked_banner')), findsNothing);
      expect(find.byKey(const Key('storage_restored_banner')), findsNothing);
    });

    testWidgets('blocked notice shows required text and no reset action', (
      tester,
    ) async {
      final health = StorageHealth()..reportBlocked('k');
      await tester.pumpWidget(_host(health));
      await tester.pumpAndSettle();
      expect(
        find.text('저장 데이터에 문제가 발생했습니다. 기존 데이터를 보호하기 위해 변경을 중단했습니다.'),
        findsOneWidget,
      );
      final banner = find.byKey(const Key('storage_blocked_banner'));
      expect(
        find.descendant(of: banner, matching: find.byType(ButtonStyleButton)),
        findsNothing,
      );
    });

    testWidgets('restored notice can be acknowledged', (tester) async {
      final health = StorageHealth()..reportRestored('k');
      await tester.pumpWidget(_host(health, locale: const Locale('en')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('storage_restored_banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('storage_restored_dismiss')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('storage_restored_banner')), findsNothing);
      expect(health.hasRestored, isFalse);
    });
  });
}
