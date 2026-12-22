import 'dart:io';

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:veyra/app/app.dart';
import 'package:veyra/app/providers.dart';
import 'package:veyra/core/database/local_database.dart';
import 'package:veyra/core/database/seed.dart';
import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/core/models/entities.dart';

const supabaseUrl = String.fromEnvironment('NEXT_PUBLIC_SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment(
  'NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY',
);
const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SupabaseClient? supabaseClient;
  if (supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
    supabaseClient = Supabase.instance.client;
  }
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Inter',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final db = LocalDatabase.device();
  try {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'vault'),
    );
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('demo-session') ?? false)) {
      await clearDemoSeed(db, dir);
    }
    for (final row in await db.rows('message')) {
      final m = ChatMessage.fromJson(row);
      if ([MessageStatus.sending, MessageStatus.queued].contains(m.status)) {
        await db.put(
          'message',
          m.id,
          m.copyWith(status: MessageStatus.failed).toJson(),
          parent: m.roomId,
          date: m.created,
        );
      }
    }
    runApp(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          directoryProvider.overrideWithValue(dir),
          preferencesProvider.overrideWithValue(prefs),
          supabaseClientProvider.overrideWithValue(supabaseClient),
        ],
        child: const VeyraApp(),
      ),
    );
  } catch (e) {
    await db.close();
    runApp(
      CupertinoApp(
        home: AppPageScaffold(
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppEmptyState(
                    LucideIcons.circleAlert,
                    'Couldn’t open local storage',
                    e.toString(),
                  ),
                  AppButton('Retry', main),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
