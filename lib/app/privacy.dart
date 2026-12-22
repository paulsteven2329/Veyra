import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:local_auth/local_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:veyra/core/design_system/ui.dart';

import 'providers.dart';

typedef RowData = Map<String, dynamic>;
final liveProvider = Provider(
  (ref) => ref.watch(supabaseChatRepositoryProvider)?.client,
);
final activityProvider = StreamProvider((ref) async* {
  final db = ref.watch(liveProvider);
  if (db == null) return;
  while (ref.mounted) {
    yield await db.from('chat_activity').select();
    await Future<void>.delayed(const Duration(seconds: 15));
  }
});
String presence(WidgetRef ref, String id) {
  final row = ref
      .watch(activityProvider)
      .value
      ?.where((x) => x['user_id'] == id)
      .firstOrNull;
  if (row == null || row['visible'] != true) return 'Status hidden';
  final seen = DateTime.parse(row['seen']).toLocal();
  if (row['active'] == true && DateTime.now().difference(seen).inSeconds < 50) {
    return 'Online';
  }
  return 'Last seen ${seen.toString().substring(0, 16)}';
}

final muteProvider = StreamProvider(
  (ref) =>
      ref
          .watch(liveProvider)
          ?.from('chat_mutes')
          .stream(primaryKey: ['user_id', 'target'])
          .map((rows) => rows.map((r) => r['target'] as String).toSet()) ??
      Stream.value(<String>{}),
);
Future<bool> biometric() async {
  try {
    return await LocalAuthentication().authenticate(
      localizedReason: 'Unlock Veyra on this device',
      biometricOnly: true,
    );
  } catch (_) {
    return false;
  }
}

Future<void> guarded(BuildContext c, Future<void> Function() work) async {
  try {
    await work();
  } catch (e) {
    if (c.mounted) {
      await alert(c, 'Couldn’t complete this action', e.toString());
    }
  }
}

class DeviceGate extends ConsumerStatefulWidget {
  const DeviceGate(this.child, this.db, {super.key});
  final Widget child;
  final SupabaseClient db;
  static GateState of(BuildContext c) =>
      c.findAncestorStateOfType<GateState>()!;
  @override
  ConsumerState<DeviceGate> createState() => GateState();
}

class GateState extends ConsumerState<DeviceGate> with WidgetsBindingObserver {
  late final db = widget.db;
  late final uid = db.auth.currentUser!.id;
  late final prefs = ref.read(preferencesProvider);
  bool flag(String key) => prefs.getBool('$uid/$key') ?? false;
  Future<void> set(String key, bool v) async {
    await prefs.setBool('$uid/$key', v);
    if (mounted) setState(() {});
  }

  late bool locked = flag('lock');
  bool busy = false, active = true;
  Timer? pulse, hide;
  String? banner;
  late final RealtimeChannel channel;
  StreamSubscription<String>? refresh;
  final obscured = ValueNotifier(false);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    channel = db.channel('alerts-$uid');
    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'direct_messages',
      callback: (event) {
        final row = event.newRecord;
        if (!mounted ||
            !active ||
            locked ||
            !flag('banner') ||
            obscured.value ||
            [
              row['sender_id'],
              row['author_id'],
              row['creator_id'],
            ].contains(uid)) {
          return;
        }
        final target = row['connection_id'];
        final muted = ref.read(muteProvider).value;
        if (muted == null || muted.contains(target)) return;
        hide?.cancel();
        setState(
          () => banner = flag('preview')
              ? 'New • ${row['body'] ?? ''}'
              : 'New message',
        );
        hide = Timer(const Duration(seconds: 4), () {
          if (mounted) setState(() => banner = null);
        });
      },
    );
    channel.subscribe();
    pulse = Timer.periodic(const Duration(seconds: 25), (_) {
      if (active && !locked) heartbeat();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (locked) {
        unlock();
      } else {
        start();
      }
    });
  }

  Future<void> heartbeat() async {
    try {
      if (db.auth.currentUser?.id == uid) {
        await db.rpc('veyra_activity', params: {'online': active && !locked});
      }
    } catch (_) {}
  }

  Future<void> start() async {
    heartbeat();
    if (!flag('asked')) {
      await set('asked', true);
      if (mounted) setState(() => setup = true);
    } else if (flag('push')) {
      try {
        await register();
      } catch (_) {
        await set('push', false);
      }
    }
  }

  bool setup = false;
  Future<void> unlock() async {
    if (busy) return;
    busy = true;
    final ok = await biometric();
    busy = false;
    if (ok && mounted && active) {
      setState(() => locked = false);
      start();
    }
  }

  late final Future<bool> pushConfigured = _configured();
  Future<bool> _configured() async {
    if (!Platform.isAndroid) return Platform.isIOS;
    return await const MethodChannel('veyra/push')
            .invokeMethod<bool>('configured') ??
        false;
  }

  Future<void> register() async {
    if (!await pushConfigured) throw const _DeniedPush(missingBuild);
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    final f = FirebaseMessaging.instance;
    final status = await f.requestPermission();
    if (status.authorizationStatus == AuthorizationStatus.denied) {
      throw const _DeniedPush(permissionDenied);
    }
    await f.setAutoInitEnabled(true);
    Future<void> save(String token) async {
      if (!mounted || db.auth.currentUser?.id != uid) return;
      await db.from('device_push_tokens').upsert({
        'user_id': uid,
        'token': token,
        'platform': Platform.operatingSystem,
        'previews': flag('preview'),
      }, onConflict: 'token');
      await prefs.setString('$uid/token', token);
    }

    // Existing installations also need their current token when no refresh fires.
    // ignore: deprecated_member_use
    final token = await f.getToken();
    if (token == null) throw Exception('Push registration unavailable.');
    await save(token);
    await refresh?.cancel();
    refresh = f.onRegistered.listen((t) => save(t).catchError((_) {}));
  }

  Future<void> unregister() async {
    await refresh?.cancel();
    final token = prefs.getString('$uid/token');
    if (token != null) {
      await db
          .from('device_push_tokens')
          .delete()
          .eq('token', token)
          .eq('user_id', uid);
      await prefs.remove('$uid/token');
    }
    if (Firebase.apps.isNotEmpty) {
      await FirebaseMessaging.instance.setAutoInitEnabled(false);
      await FirebaseMessaging.instance.unregister();
    }
    await set('push', false);
  }

  Future<void> change(String key, bool v) async {
    if (key == 'lock' && !await biometric()) {
      throw Exception(
        'Fingerprint or face verification required. Check biometric enrollment.',
      );
    }
    if (key == 'push') {
      if (v) {
        if (!await pushConfigured) throw const _DeniedPush(missingBuild);
        if (Platform.isAndroid &&
            !await Permission.notification.request().isGranted) {
          throw const _DeniedPush(permissionDenied);
        }
        try {
          await register();
        } on PostgrestException {
          rethrow;
        } on _DeniedPush {
          rethrow;
        } catch (_) {
          throw const _DeniedPush(
            'Firebase registration failed. Check your connection and try again.',
          );
        }
      } else {
        await unregister();
      }
    }
    if (key == 'preview' && flag('push')) {
      await db
          .from('device_push_tokens')
          .update({'previews': v})
          .eq('token', prefs.getString('$uid/token')!);
    }
    await set(key, v);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      active = false;
      obscured.value = true;
      setState(() {
        banner = null;
        if (flag('lock')) locked = true;
      });
      heartbeat();
    } else if (state == AppLifecycleState.resumed) {
      active = true;
      obscured.value = false;
      if (locked) {
        unlock();
      } else {
        heartbeat();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pulse?.cancel();
    hide?.cancel();
    refresh?.cancel();
    db.removeChannel(channel);
    obscured.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    ref.watch(muteProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked || setup,
          child: ExcludeFocus(excluding: locked || setup, child: widget.child),
        ),
        if (locked || setup)
          AppPageScaffold(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(24),
                    children: [
                      const Center(child: BrandMark(size: 64)),
                      const SizedBox(height: 24),
                      if (locked)
                        AppButton('Unlock with biometrics', unlock)
                      else ...[
                        Text(
                          'Make Veyra yours',
                          textAlign: TextAlign.center,
                          style: type(c, 26, weight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Choose what to allow on this phone. You can change these options in Settings.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        const PrivacyOptions(setup: true),
                        const SizedBox(height: 16),
                        AppButton(
                          'Continue',
                          () => setState(() => setup = false),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (banner != null && !locked && !setup)
          Positioned(
            top: MediaQuery.paddingOf(c).top + 8,
            left: 12,
            right: 12,
            child: CupertinoButton.filled(
              onPressed: () => setState(() => banner = null),
              child: Text(
                banner!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }
}

const missingBuild =
    'Phone notifications need a Firebase-enabled version of Veyra. In-app banners still work.';
const permissionDenied = 'Allow notifications for Veyra in phone settings.';

class _DeniedPush implements Exception {
  const _DeniedPush(this.message);
  final String message;
}

class PrivacyOptions extends StatefulWidget {
  const PrivacyOptions({super.key, this.setup = false, this.security = false});
  final bool setup, security;
  @override
  State<PrivacyOptions> createState() => _Options();
}

class _Options extends State<PrivacyOptions> {
  String? pending, failed, error;
  Future<void> change(GateState g, String key, bool v) async {
    setState(() {
      pending = key;
      failed = null;
      error = null;
    });
    try {
      await g.change(key, v);
    } catch (e) {
      failed = key;
      error = switch (e) {
        _DeniedPush() => e.message,
        PostgrestException(code: '42501') => 'Supabase denied access to this device’s notification settings. Sign in again or check the token policy.',
        PostgrestException(code: '23505') => 'This phone is still registered to another account. Sign out of that account first.',
        PostgrestException() => 'Could not save notification settings to Supabase. Check the connection and retry.',
        _ when key == 'lock' =>
          'Verify your fingerprint or face to change the app lock.',
        _ => 'Could not save this setting. Try again.',
      };
    } finally {
      if (mounted) setState(() => pending = null);
    }
  }

  @override
  Widget build(BuildContext c) {
    final g = DeviceGate.of(c);
    return FutureBuilder<bool>(
      future: g.pushConfigured,
      builder: (c, state) {
        final available = state.data == true;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.setup ? 0 : 20),
          child: Column(
            children: [
              for (final entry in {
                if (widget.setup || widget.security)
                  'lock': 'Biometric app lock',
                if (!widget.security) ...{
                  'banner': 'In-app banners',
                  'push': 'Phone notifications',
                  'preview': 'Message previews',
                },
              }.entries)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: resolve(c, line), width: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.value,
                              style: type(c, 16, weight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (pending == entry.key)
                            const CupertinoActivityIndicator()
                          else
                            Semantics(
                              label: entry.value,
                              child: AppToggle(
                                value: g.flag(entry.key),
                                onChanged:
                                    pending != null ||
                                        (entry.key == 'push' &&
                                            !available &&
                                            !g.flag('push'))
                                    ? null
                                    : (v) => change(g, entry.key, v),
                              ),
                            ),
                        ],
                      ),
                      if (entry.key == 'push' &&
                          !available &&
                          state.connectionState == ConnectionState.done)
                        Text(missingBuild, style: type(c, 14, color: sub)),
                      if (entry.key == 'preview')
                        Text(
                          'Show message text in banners and on the lock screen.',
                          style: type(c, 14, color: sub),
                        ),
                      if (failed == entry.key) ...[
                        Text(
                          error!,
                          style: type(c, 14, color: CupertinoColors.systemRed),
                        ),
                        if (error == permissionDenied)
                          AppAction(
                            padding: EdgeInsets.zero,
                            onPressed: openAppSettings,
                            child: const Text('Open phone settings'),
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
