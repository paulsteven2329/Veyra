import 'dart:convert';
import 'dart:io';

import 'package:veyra/features/chat/data/repositories/local_chat_repository.dart';
import 'package:veyra/features/chat/presentation/screens/conversation_screen.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veyra/app/app.dart';
import 'package:veyra/app/providers.dart';
import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/core/database/local_database.dart';
import 'package:drift/native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(
          rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
        ))
        .load();
    final data = rootBundle.load('assets/fonts/Inter.ttf');
    for (final family in [
      'Inter',
      '.SF Pro Text',
      '.SF Pro Display',
      'CupertinoSystemText',
      'CupertinoSystemDisplay',
    ]) {
      await (FontLoader(family)..addFont(data)).load();
    }
  });
  const previews = bool.fromEnvironment('VEYRA_PREVIEWS');
  for (final (width, height) in const [
    (360.0, 800.0),
    (390.0, 844.0),
    (430.0, 932.0),
    (720.0, 860.0),
    (768.0, 1024.0),
    (1024.0, 768.0),
    (1366.0, 768.0),
    (1440.0, 900.0),
    (1920.0, 1080.0),
  ]) {
    for (final mode in const ['Dark', 'Light']) {
      if (!previews && ![360, 720, 768, 1366].contains(width)) continue;
      testWidgets('Explore Demo and switch tabs at $width $mode', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, height);
        if (width == 720) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({
          'appearance-settings': jsonEncode({'appearance': mode}),
        });
        final prefs = await SharedPreferences.getInstance();
        final directory = Directory.systemTemp.createTempSync('veyra-widget');
        final db = LocalDatabase(
          NativeDatabase(File('${directory.path}/demo.sqlite')),
        );
        addTearDown(db.close);
        addTearDown(() => directory.delete(recursive: true));
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            directoryProvider.overrideWithValue(directory),
            preferencesProvider.overrideWithValue(prefs),
            chatRoomsProvider.overrideWith(
              (ref) => Stream.value([
                for (final i in [0, 1])
                  ChatRoom(
                    id: 'room$i',
                    name: i == 0 ? 'Mira Sen' : 'Noah Lane',
                    members: const ['me', 'peer'],
                    type: ConversationType.personal,
                    pinned: i == 0,
                    archived: false,
                    muted: false,
                    unread: i,
                    color: i,
                    updated: DateTime.now(),
                    preview: 'See you at the studio.',
                  ),
              ]),
            ),
            contactsProvider.overrideWith((ref) => Stream.value(<Contact>[])),
            chatMessagesProvider.overrideWith(
              (ref, key) => Stream.value([
                makeMessage(key.$1, 'Great. See you there!', author: 'peer'),
                makeMessage(
                  key.$1,
                  'The studio opens at nine.',
                  author: 'peer',
                ),
                makeMessage(
                  key.$1,
                  'Are we still meeting tomorrow?',
                ).copyWith(status: MessageStatus.sent),
              ]),
            ),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const RepaintBoundary(
              key: ValueKey('scene'),
              child: VeyraApp(),
            ),
          ),
        );
        if (width != 720) {
          await tester.pump(const Duration(milliseconds: 120));
          expect(find.byType(SplashScreen), findsOneWidget);
        }
        await tester.pumpAndSettle();
        expect(find.text('Explore demo'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.text('Explore demo'));
          for (var i = 0; i < 100 && !container.read(sessionProvider); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        Future<void> visit(String name) async {
          final item = find.text(name).last;
          await tester.ensureVisible(item);
          await tester.pumpAndSettle();
          await tester.tap(item);
          await tester.pumpAndSettle();
        }

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();
        Future<void> capture(String page) async {
          if (previews && [390, 1366].contains(width)) {
            await expectLater(
              find.byKey(const ValueKey('scene')),
              matchesGoldenFile(
                '../docs/previews/emerald/${width.toInt()}-$mode-$page.png',
              ),
            );
          }
        }

        await visit('Chats');
        await capture('chats');
        expect(find.text('Search conversations'), findsOneWidget);
        await tester.tap(find.text('Unread'));
        await tester.pumpAndSettle();
        expect(find.text('Mira Sen'), findsNothing);
        expect(find.text('Noah Lane'), findsOneWidget);
        await tester.tap(find.text('Pinned'));
        await tester.pumpAndSettle();
        expect(find.text('Noah Lane'), findsNothing);
        await tester.tap(find.text('Mira Sen'));
        await tester.pumpAndSettle();
        expect(find.text('Great. See you there!'), findsOneWidget);
        expect(
          tester
              .widgetList<MessageBubble>(find.byType(MessageBubble))
              .where((b) => b.joinedAbove),
          hasLength(1),
        );
        await capture('conversation');
        if (width < 760) {
          expect(find.text('Moments'), findsNothing);
          await tester.tap(find.bySemanticsLabel('Back to chats').first);
          await tester.pumpAndSettle();
        }
        await visit('Profile');
        await capture('profile');
        expect(find.text('You'), findsOneWidget);
        await visit('All');
        expect(find.text('Tree'), findsOneWidget);
        await visit('Tree');
        await visit('Home');
        expect(find.text('Sign in to join Veyra.'), findsOneWidget);
        await visit('Create');
        await visit('Home');
        expect(find.text('Explore'), findsNothing);
        expect(find.text('Notifications'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final dark in [false, true]) {
    testWidgets('Welcome golden ${dark ? "dark" : "light"}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      SharedPreferences.setMockInitialValues({
        'appearance-settings': '{"appearance":"System"}',
      });
      final prefs = await SharedPreferences.getInstance();
      final db = LocalDatabase(NativeDatabase.memory());
      final directory = Directory.systemTemp.createTempSync('veyra-widget');
      addTearDown(db.close);
      addTearDown(() => directory.delete(recursive: true));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            preferencesProvider.overrideWithValue(prefs),
          ],
          child: const RepaintBoundary(
            key: ValueKey('scene'),
            child: VeyraApp(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('scene')),
        matchesGoldenFile('goldens/welcome_${dark ? "dark" : "light"}.png'),
      );
    });
  }
}
