// Offline fixture rendering for the portfolio. No hosted credentials or data.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yet_another_json_isolate/yet_another_json_isolate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:veyra/core/design_system/theme.dart';
import 'package:veyra/features/feed/social_page.dart';

class PreviewJson extends Fake implements YAJsonIsolate {
  @override
  Future<dynamic> decode(String value) async => jsonDecode(value);
  @override
  Future<String> encode(Object? value) async => jsonEncode(value);
  @override
  Future<void> initialize() async {}
  @override
  Future<void> dispose() async {}
}

class PreviewSink extends Fake implements WebSocketSink {
  @override
  void add(dynamic data) {}
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
}

class PreviewSocket extends Fake implements WebSocketChannel {
  @override
  Future<void> get ready => Future.value();
  @override
  Stream<dynamic> get stream => const Stream.empty();
  @override
  WebSocketSink get sink => PreviewSink();
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Render the social screen with synthetic content', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
    await (FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(
          rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
        ))
        .load();
    final materialFont = File(
      '/home/kincon147/snap/flutter/common/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (materialFont.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(materialFont.readAsBytesSync())),
          ))
          .load();
    }
    const me = '11111111-1111-1111-1111-111111111111';
    const mira = '22222222-2222-2222-2222-222222222222';
    const noah = '33333333-3333-3333-3333-333333333333';
    const post = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    var liked = false;
    final profiles = [
      {
        'id': me,
        'display_name': 'Alex Morgan',
        'username': 'alexmorgan',
        'bio': 'Design and technology',
      },
      {
        'id': mira,
        'display_name': 'Mira Sen',
        'username': 'mira',
        'bio': 'Building thoughtful products',
      },
      {
        'id': noah,
        'display_name': 'Noah Lane',
        'username': 'noah',
        'bio': 'Software and photography',
      },
    ];
    final isolate = PreviewJson();
    final client = SupabaseClient(
      'https://example.invalid',
      'fixture-only',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      isolate: isolate,
      realtimeClientOptions: RealtimeClientOptions(
        transport: (_, _) => PreviewSocket(),
        timeout: const Duration(milliseconds: 100),
        connectionCloseTimeout: const Duration(milliseconds: 100),
        disconnectOnEmptyChannelsAfter: Duration.zero,
      ),
      httpClient: MockClient((req) async {
        final table = req.url.pathSegments.last;
        if (table == 'post_likes' && req.method == 'POST') {
          liked = true;
          return http.Response('', 201, request: req);
        }
        final rows = switch (table) {
          'profiles' => profiles,
          'followers' => [
            {'followed_id': mira},
          ],
          'post_likes' =>
            liked
                ? [
                    {'post_id': post},
                  ]
                : [],
          'posts' => [
            {
              'id': post,
              'author_id': mira,
              'body': 'Small steps make ambitious ideas happen. What are you building this week? #BuildTogether',
              'created_at': '2026-12-22T09:12:00Z',
              'visibility': 'public',
              'post_likes': [
                {'count': liked ? 13 : 12},
              ],
              'post_media': [],
            },
            {
              'id': 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
              'author_id': noah,
              'body': 'Loved today’s conversation about clean architecture. The best systems make room for people and ideas. #Technology',
              'created_at': '2026-12-22T08:48:00Z',
              'visibility': 'public',
              'post_likes': [
                {'count': 8},
              ],
              'post_media': [],
            },
          ],
          'social_notifications' => [
            {
              'id': 'cccccccc-cccc-cccc-cccc-cccccccccccc',
              'actor_id': mira,
              'kind': 'followed you',
              'created_at': '2026-12-22T09:12:00Z',
              'read_at': null,
            },
          ],
          _ => [],
        };
        return http.Response(
          jsonEncode(rows),
          200,
          request: req,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    String part(Map<String, dynamic> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    await client.auth.recoverSession(
      jsonEncode({
        'access_token':
            '${part({'alg': 'none'})}.${part({'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400, 'sub': me, 'role': 'authenticated'})}.fixture',
        'token_type': 'bearer',
        'user': {
          'id': me,
          'aud': 'authenticated',
          'created_at': '2026-12-22T00:00:00Z',
        },
      }),
    );
    Future<void> page(String path) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: veyraTheme(Brightness.dark),
          home: Scaffold(
            body: RepaintBoundary(
              key: const ValueKey('scene'),
              child: SocialPage(path, key: ValueKey(path), db: client),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> capture(String name) async {
      await expectLater(
        find.byKey(const ValueKey('scene')),
        matchesGoldenFile('../docs/linkedin/frames/social-$name.png'),
      );
    }

    await page('home');
    await capture('feed');
    await tester.tap(find.byTooltip('Like').first);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byTooltip('Unlike'), findsOneWidget);
    await capture('liked');
    await page('explore');
    await capture('explore');
    await page('notifications');
    await capture('notifications');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await client.realtime.disconnect();
    client.auth.dispose();
    await tester.pump(const Duration(milliseconds: 20));
  });
}
