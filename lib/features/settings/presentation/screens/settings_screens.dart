import 'package:veyra/core/design_system/connection_tree.dart';
import 'package:veyra/features/chat/data/repositories/supabase_chat_repository.dart';
import 'package:veyra/core/account_request.dart';
import 'package:veyra/core/design_system/profile_header.dart';
import 'package:veyra/app/privacy.dart';

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import 'package:veyra/app/providers.dart';
import 'package:veyra/core/database/seed.dart';
import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/core/models/entities.dart';
import 'package:veyra/features/chat/data/repositories/local_chat_repository.dart';
import 'package:veyra/features/settings/data/repositories/local_settings_repository.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({this.page = '', super.key});
  final String page;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final db = ref.watch(liveProvider);
    final s = ref.watch(settingsProvider),
        profile = ref.watch(profileProvider).value;
    final control = ref.read(settingsProvider.notifier);
    Widget link(String name, String path, IconData icon) =>
        AppListTile(name, leading: Icon(icon), onTap: () => c.push(path));
    Widget toggle(
      String name,
      bool value,
      ValueChanged<bool> change, {
      String? detail,
    }) => AppListTile(
      name,
      subtitle: detail,
      trailing: AppToggle(value: value, onChanged: change),
    );
    Future<void> clearChats() async {
      final repo = ref.read(chatRepositoryProvider);
      for (final r in await ref.read(chatRoomsProvider.future)) {
        await repo.deleteRoom(r.id);
      }
      final dir = Directory(
        p.join(ref.read(directoryProvider).parent.path, 'attachments'),
      );
      if (await dir.exists()) await dir.delete(recursive: true);
    }

    final title = page.isEmpty
        ? 'Your profile'
        : page[0].toUpperCase() + page.substring(1);
    final content = <Widget>[
      if (page.isEmpty)
        AsyncPanel(
          ref.watch(profileProvider),
          (person) => _Profile(person, key: ValueKey(person.id)),
        ),
      if (page == 'preferences') ...[
        const AppSection('Preferences'),
        link('Appearance', '/settings/appearance', LucideIcons.sunMoon),
        link('Notifications', '/settings/notifications', LucideIcons.bell),
        link('Privacy', '/settings/privacy', LucideIcons.shield),
        if (db == null)
          link(
            'Archived conversations',
            '/chats?archive=1',
            LucideIcons.archive,
          ),
        const AppSection('Application'),
        link('Storage', '/settings/storage', LucideIcons.hardDrive),
        link('About Veyra', '/settings/about', LucideIcons.info),
        AppAction(
          onPressed: () async {
            if (db != null) {
              await DeviceGate.of(c).unregister();
            }
            await ref.read(sessionProvider.notifier).setActive(false);
            if (c.mounted) c.go('/onboarding');
          },
          child: Text(db == null ? 'Leave demo session' : 'Sign out'),
        ),
      ],
      if (page == 'appearance') ...[
        const AppSection('Appearance'),
        for (final v in ['System', 'Light', 'Dark'])
          AppListTile(
            v,
            trailing: Icon(
              s.appearance == v ? LucideIcons.circleCheck : LucideIcons.circle,
            ),
            onTap: () => control.save(s.copyWith(appearance: v)),
          ),
        const AppSection('Accent'),
        for (final entry in accents.entries)
          AppListTile(
            entry.key,
            leading: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: entry.value,
              ),
            ),
            trailing: Icon(
              s.accent == entry.key
                  ? LucideIcons.circleCheck
                  : LucideIcons.circle,
            ),
            onTap: () => control.save(s.copyWith(accent: entry.key)),
          ),
        const AppSection('Text size'),
        for (final v in [1.0, 1.15, 1.3])
          AppListTile(
            '${(v * 100).round()}%',
            trailing: Icon(
              s.textScale == v ? LucideIcons.circleCheck : LucideIcons.circle,
            ),
            onTap: () => control.save(s.copyWith(textScale: v)),
          ),
      ],
      if (db != null && (page == 'privacy' || page == 'notifications')) ...[
        PrivacyOptions(security: page == 'privacy'),
        if (page == 'privacy')
          FutureBuilder(
            future: db
                .from('profiles')
                .select('private_account')
                .eq('id', db.auth.currentUser!.id)
                .single(),
            builder: (c, snapshot) {
              if (!snapshot.hasData) {
                return const AppListTile(
                  'Private account',
                  subtitle: 'Account privacy unavailable',
                );
              }
              return AppListTile(
                'Private account',
                subtitle: snapshot.data!['private_account'] == true
                    ? 'Only accepted connections see your non-private posts'
                    : 'Public posts are discoverable',
                onTap: () async {
                  final value = snapshot.data!['private_account'] != true;
                  if (!await confirm(
                    c,
                    'Change account privacy?',
                    value
                        ? 'Limit posts to accepted connections.'
                        : 'Allow public posts to be discoverable again.',
                  )) {
                    return;
                  }
                  try {
                    await db
                        .from('profiles')
                        .update({'private_account': value})
                        .eq('id', db.auth.currentUser!.id);
                    if (c.mounted) c.go('/settings');
                  } catch (_) {
                    if (c.mounted) {
                      await alert(
                        c,
                        'Could not update privacy',
                        'Check the database migration and retry.',
                      );
                    }
                  }
                },
              );
            },
          ),
        if (page == 'privacy')
          AppListTile(
            'Account deletion',
            leading: const Icon(LucideIcons.userMinus),
            onTap: () => accountRequest(c, db),
          ),
        if (page == 'privacy')
          toggle(
            'Share online and last seen',
            ref
                    .watch(activityProvider)
                    .value
                    ?.where((r) => r['user_id'] == db.auth.currentUser?.id)
                    .firstOrNull?['visible'] ??
                true,
            (v) => guarded(c, () async {
              await db.from('chat_activity').upsert({
                'user_id': db.auth.currentUser!.id,
                'visible': v,
              });
              ref.invalidate(activityProvider);
            }),
          ),
      ],
      if (db == null && page == 'privacy') ...[
        const AppSection('Demo conversations'),
        toggle(
          'Show simulated online status',
          s.lastSeen,
          (v) => control.save(s.copyWith(lastSeen: v)),
        ),
        toggle(
          'Simulate read receipts',
          s.receipts,
          (v) => control.save(s.copyWith(receipts: v)),
        ),
        AppListTile(
          'Clear conversation data',
          subtitle: 'Deletes local chats and chat attachments.',
          onTap: () async {
            if (await confirm(
              c,
              'Clear all chats?',
              'This removes personal and group conversations on this device.',
            )) {
              await clearChats();
            }
          },
        ),
      ],
      if (db == null && page == 'notifications') ...[
        const AppSection('In-app preferences'),
        toggle(
          'Show message previews',
          s.previews,
          (v) => control.save(s.copyWith(previews: v)),
        ),
        toggle(
          'Unread tab badge',
          s.notifications,
          (v) => control.save(s.copyWith(notifications: v)),
        ),
      ],
      if (page == 'profile' && profile != null) ...[
        const SizedBox(height: 20),
        Center(child: ProfileAvatar(profile, size: 80)),
        if (db != null)
          AppListTile(
            'Google account',
            subtitle: db.auth.currentUser?.email,
            leading: const Icon(LucideIcons.lock),
          ),
        AppAction(
          onPressed: () async {
            final result = await FilePicker.platform.pickFiles(
              type: FileType.image,
            );
            if (result?.files.first.path == null) return;
            final dir = ref.read(directoryProvider).parent;
            final path = p.join(
              dir.path,
              'avatar-${uuid.v4()}${p.extension(result!.files.first.name)}',
            );
            await File(result.files.first.path!).copy(path);
            await ref
                .read(authRepositoryProvider)
                .profile(profile.copyWith(picture: p.basename(path)));
            if (profile.picture.isNotEmpty) {
              final old = File(p.join(dir.path, p.basename(profile.picture)));
              if (await old.exists()) await old.delete();
            }
          },
          child: const Text('Change photo'),
        ),
        for (final field in ['Display name', 'Username', 'Bio'])
          AppListTile(
            field,
            subtitle: switch (field) {
              'Username' => profile.username,
              'Bio' =>
                profile.bio.isEmpty ? 'Add a short introduction' : profile.bio,
              _ => profile.name,
            },
            onTap: () async {
              final newValue = await prompt(c, field, switch (field) {
                'Username' => profile.username,
                'Bio' => profile.bio,
                _ => profile.name,
              });
              if (newValue != null) {
                await ref.read(authRepositoryProvider).profile(switch (field) {
                  'Username' => profile.copyWith(username: newValue),
                  'Bio' => profile.copyWith(bio: newValue),
                  _ => profile.copyWith(name: newValue),
                });
              }
            },
          ),
      ],
      if (page == 'storage') ...[
        FutureBuilder(
          future: ref
              .read(databaseProvider)
              .customSelect(
                "SELECT COALESCE(SUM(length(CAST(data AS BLOB))),0) AS size FROM records WHERE kind = 'message'",
              )
              .getSingle(),
          builder: (c, s) => AppListTile(
            'Stored message data',
            subtitle: s.hasData
                ? bytes(s.data!.read<int>('size'))
                : 'Calculating…',
          ),
        ),
        AppListTile(
          'Clear image cache',
          onTap: () {
            PaintingBinding.instance.imageCache.clear();
            PaintingBinding.instance.imageCache.clearLiveImages();
            alert(
              c,
              'Cache cleared',
              'In-memory image previews have been cleared.',
            );
          },
        ),
      ],
      if (page == 'about') ...[
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: BrandMark(size: 68),
          ),
        ),
        AppListTile(
          'Veyra',
          subtitle: db == null ? 'Version 1.0.0 · Demo' : 'Version 1.0.0',
        ),
        const AppListTile(
          'Privacy',
          subtitle: 'Shared messages and posts are stored in your account.',
        ),
        link(
          'Open-source licenses',
          '/settings/licenses',
          LucideIcons.bookOpen,
        ),
        if (db == null) ...[
          const AppSection('Simulation controls'),
          toggle(
            'Fail new outgoing messages',
            s.failSend,
            (v) => control.save(s.copyWith(failSend: v)),
            detail: 'Retry a failed message to deliver it.',
          ),
          AppListTile(
            'Reset demo data',
            onTap: () async {
              if (!await confirm(
                c,
                'Reset this demo?',
                'Your demo conversations, profile and preferences will be replaced with the original examples.',
              )) {
                return;
              }
              await clearChats();
              final db = ref.read(databaseProvider);
              if (profile != null && profile.picture.isNotEmpty) {
                final file = File(
                  p.join(
                    ref.read(directoryProvider).parent.path,
                    p.basename(profile.picture),
                  ),
                );
                if (await file.exists()) await file.delete();
              }
              await db.transaction(() async {
                for (final kind in ['profile', 'meta', 'contact']) {
                  await db.remove(kind);
                }
              });
              await seed(db, ref.read(directoryProvider));
              await control.save(defaults);
              if (c.mounted) c.go('/chats');
            },
          ),
        ],
      ],
      if (page == 'licenses')
        FutureBuilder(
          future: LicenseRegistry.licenses.toList(),
          builder: (c, s) => s.hasData
              ? Column(
                  children: [
                    for (final entry in s.data!)
                      AppListTile(
                        entry.packages.join(', '),
                        onTap: () => alert(
                          c,
                          entry.packages.join(', '),
                          entry.paragraphs.map((p) => p.text).join('\n\n'),
                        ),
                      ),
                  ],
                )
              : const AppLoadingIndicator(),
        ),
    ];
    return AppPageScaffold(
      navigationBar: page.isEmpty ? null : AppTopBar(title: Text(title)),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: ListView(
              children: [
                if (page.isEmpty)
                  AppNavigationBar(
                    title,
                    action: AppIconButton(
                      LucideIcons.settings2,
                      'App settings',
                      () => c.push('/settings/preferences'),
                    ),
                  ),
                ...content,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile(this.profile, {super.key});
  final UserProfile profile;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final email = ref.watch(liveProvider)?.auth.currentUser?.email;
    final live = ref.watch(liveProvider) != null;
    final accent = resolve(c, blue);
    final base = resolve(c, surface);
    return Arrival(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ProfileHeader(
              name: profile.name,
              detail: ['@${profile.username}', ?email].join(' · '),
              bio: profile.bio,
              accent: accent,
              base: base,
              foreground: resolve(c, ink),
              secondary: resolve(c, sub),
              avatar: SoftButton(
                ProfileAvatar(profile, size: 86),
                () => c.push('/settings/profile'),
              ),
              edit: SoftButton(
                const Padding(
                  padding: EdgeInsets.all(13),
                  child: Icon(
                    LucideIcons.pencil,
                    size: 18,
                    semanticLabel: 'Edit profile',
                  ),
                ),
                () => c.push('/settings/profile'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: live
                ? ref
                      .watch(discoverableUsersProvider)
                      .when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const Center(
                          child: Text('Connections unavailable'),
                        ),
                        data: (people) => ConnectionTree(
                          name: profile.name,
                          nodes: [
                            for (final p in people)
                              if (p.connectionState ==
                                      UserConnectionStatus.connected &&
                                  p.connectionId != null)
                                TreeNode(
                                  p.name,
                                  () => c.push('/chats/${p.connectionId}'),
                                  match: p.match,
                                ),
                          ],
                        ),
                      )
                : ConnectionTree(
                    name: profile.name,
                    nodes: [
                      for (final room
                          in ref.watch(chatRoomsProvider).value ??
                              const <ChatRoom>[])
                        if (room.type == ConversationType.personal &&
                            !room.archived)
                          TreeNode(
                            room.name,
                            () => c.push('/chats/${room.id}'),
                          ),
                    ],
                  ),
          ),
          AppListTile(
            'Groups',
            leading: const Icon(LucideIcons.users),
            onTap: () => c.go('/spaces'),
          ),
          AppListTile(
            'Your posts',
            leading: const Icon(LucideIcons.fileText),
            onTap: () => c.go('/profile'),
          ),
          AppListTile(
            'Bookmarks',
            leading: const Icon(LucideIcons.bookmark),
            onTap: () => c.go('/bookmarks'),
          ),
          AppListTile(
            'Connections',
            leading: const Icon(LucideIcons.users),
            onTap: () => c.go('/chats/new?filter=connected'),
          ),
        ],
      ),
    );
  }
}

class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar(this.profile, {this.size = 44, super.key});
  final UserProfile profile;
  final double size;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final fallback = AppAvatar(profile.name, 0, size: size);
    if (profile.picture.isEmpty) return fallback;
    return ClipOval(
      child: Image.file(
        File(
          p.join(
            ref.watch(directoryProvider).parent.path,
            p.basename(profile.picture),
          ),
        ),
        width: size,
        height: size,
        cacheWidth: 200,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
