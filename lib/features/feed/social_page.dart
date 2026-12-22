import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shared social workspace for the native and browser shells.
class SocialPage extends StatefulWidget {
  const SocialPage(this.page, {required this.db, this.onProfile, super.key});
  final String page;
  final SupabaseClient? db;
  final VoidCallback? onProfile;
  @override
  State<SocialPage> createState() => _SocialPageState();
}

class _SocialPageState extends State<SocialPage> {
  final draft = TextEditingController(), search = TextEditingController();
  List<Map<String, dynamic>> posts = [], people = [], alerts = [];
  Set<String> likes = {}, saved = {}, following = {}, muted = {}, blocked = {};
  String visibility = 'public', filter = 'Discover';
  String? parent, quote, cursor;
  Map<String, dynamic>? thread;
  List<String> trending = [];
  PlatformFile? image;
  final mediaUrls = <String, String>{};
  bool busy = false, more = true;
  String? error;
  SupabaseClient get db => widget.db!;
  String get me => db.auth.currentUser!.id;
  RealtimeChannel? channel;
  @override
  void initState() {
    super.initState();
    if (widget.db != null) {
      reload();
      channel = db.channel('social-${widget.page}-${identityHashCode(this)}');
      for (final table in [
        'posts',
        'post_likes',
        'social_notifications',
        'followers',
      ]) {
        channel!.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) {
            if (mounted && !busy) reload();
          },
        );
      }
      channel!.subscribe();
    }
  }

  @override
  void dispose() {
    if (channel != null) widget.db!.removeChannel(channel!);
    draft.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> act(Future<void> Function() fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message
              : e is PostgrestException
              ? e.message
              : 'Could not complete the request. Check the connection.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  int engagement(Map<String, dynamic> post) =>
      (post['post_likes'] as List?)?.firstOrNull?['count'] as int? ?? 0;
  List<String> topics(List<Map<String, dynamic>> rows) {
    final scores = <String, int>{};
    for (final row in rows.where((r) => !muted.contains(r['author_id']))) {
      final tags = RegExp(r'#[A-Za-z0-9_]+')
          .allMatches(row['body'] as String)
          .map((m) => m[0]!.toLowerCase())
          .toSet();
      for (final tag in tags) {
        scores.update(
          tag,
          (v) => v + 1 + engagement(row),
          ifAbsent: () => 1 + engagement(row),
        );
      }
    }
    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(6).map((e) => e.key).toList();
  }

  Future<void> reload() => act(() async {
    cursor = null;
    more = true;
    await load();
  });
  Future<void> load() async {
    final result = await Future.wait([
      db.from('profiles').select('id,display_name,username,bio').limit(500),
      db.from('followers').select('followed_id').eq('follower_id', me),
      db.from('post_likes').select('post_id').eq('user_id', me),
      db.from('bookmarks').select('post_id').eq('user_id', me),
      db.from('muted_users').select('user_id').eq('owner_id', me),
      db.from('blocked_users').select('user_id').eq('owner_id', me),
      db
          .from('social_notifications')
          .select()
          .order('created_at', ascending: false)
          .limit(100),
    ]);
    Set<String> ids(int i, String key) =>
        result[i].map((r) => r[key] as String).toSet();
    following = ids(1, 'followed_id');
    likes = ids(2, 'post_id');
    saved = ids(3, 'post_id');
    muted = ids(4, 'user_id');
    blocked = ids(5, 'user_id');
    people = result[0];
    alerts = result[6];
    var query = db.from('posts').select('*,post_likes(count),post_media(path)');
    if (cursor != null) {
      final parts = cursor!.split('|');
      query = query.or(
        'created_at.lt.${parts[0]},and(created_at.eq.${parts[0]},id.lt.${parts[1]})',
      );
    }
    if (thread != null) {
      final current = await db
          .from('posts')
          .select('*,post_likes(count),post_media(path)')
          .eq('id', thread!['id'])
          .maybeSingle();
      if (current == null) {
        thread = null;
        parent = null;
        quote = null;
      } else {
        thread = Map<String, dynamic>.from(current);
        await _loadQuotedPosts([thread!]);
      }
    }
    if (thread != null) {
      query = query.eq('parent_id', thread!['id']);
    } else if (widget.page == 'home') {
      query = query.isFilter('parent_id', null);
    }
    if (thread == null && widget.page == 'bookmarks') {
      if (saved.isEmpty) {
        posts = [];
        return;
      }
      query = query.inFilter('id', saved.toList());
    }
    if (thread == null && widget.page == 'profile') {
      query = query.eq('author_id', me);
    }
    if (thread == null && filter == 'Following') {
      query = query.inFilter('author_id', [me, ...following]);
    }
    if (thread == null &&
        widget.page == 'explore' &&
        search.text.trim().isNotEmpty) {
      query = query.ilike('body', '%${search.text.trim()}%');
    }
    final rows =
        (await query
                .order('created_at', ascending: false)
                .order('id', ascending: false)
                .limit(30))
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
    await _loadQuotedPosts(rows);
    for (final row in rows) {
      for (final media in row['post_media'] as List? ?? []) {
        final path = media['path'] as String;
        try {
          mediaUrls[path] = await db.storage
              .from('social-media')
              .createSignedUrl(path, 300);
        } catch (_) {
          mediaUrls.remove(path);
        }
      }
    }
    if (!mounted) return;
    setState(() {
      if (cursor == null) posts = [];
      final visible = rows
          .where((p) => !muted.contains(p['author_id']))
          .toList();
      if (thread == null && widget.page == 'home' && filter == 'Discover') {
        visible.sort((a, b) => engagement(b).compareTo(engagement(a)));
      }
      if (widget.page == 'explore' && search.text.trim().isEmpty) {
        trending = topics(visible);
      }
      posts.addAll(visible);
      more = rows.length == 30;
      if (rows.isNotEmpty) {
        cursor = '${rows.last['created_at']}|${rows.last['id']}';
      }
    });
  }

  // Fetch quoted posts separately. A PostgREST self-join requires a specific
  // self-referencing FK name to be present in the live schema cache; older
  // installs may not have it, which otherwise breaks the entire feed query.
  Future<void> _loadQuotedPosts(List<Map<String, dynamic>> rows) async {
    final ids = rows
        .map((row) => row['quote_id'])
        .whereType<String>()
        .toSet()
        .toList();
    if (ids.isEmpty) return;
    final quotedRows = await db
        .from('posts')
        .select('id,body,author_id')
        .inFilter('id', ids);
    final byId = {
      for (final quoted in quotedRows) quoted['id'] as String: quoted,
    };
    for (final row in rows) {
      final id = row['quote_id'];
      if (id is String) row['quoted'] = byId[id];
    }
  }

  String name(String id) =>
      people.where((p) => p['id'] == id).firstOrNull?['display_name'] ??
      'Veyra member';
  Future<void> publish() => act(() async {
    final body = draft.text.trim();
    if (body.isEmpty) return;
    final row = await db
        .from('posts')
        .insert({
          'body': body,
          'visibility': visibility,
          'parent_id': parent,
          'quote_id': quote,
        })
        .select('id')
        .single();
    final file = image;
    image = null;
    if (file != null) {
      final path = '$me/${row['id']}/image.${file.extension!.toLowerCase()}';
      try {
        await db.storage
            .from('social-media')
            .uploadBinary(
              path,
              file.bytes!,
              fileOptions: FileOptions(
                contentType:
                    'image/${file.extension == 'jpg' ? 'jpeg' : file.extension}',
              ),
            );
        await db.from('post_media').insert({
          'post_id': row['id'],
          'path': path,
        });
      } catch (_) {
        try {
          await db.storage.from('social-media').remove([path]);
        } catch (_) {}
        draft.clear();
        parent = null;
        quote = null;
        cursor = null;
        await load();
        throw StateError('Post saved. Image upload failed.');
      }
    }
    draft.clear();
    parent = thread?['id'];
    quote = null;
    cursor = null;
    await load();
  });
  Future<void> toggle(String table, String id, Set<String> values) =>
      act(() async {
        if (values.contains(id)) {
          await db.from(table).delete().eq('post_id', id).eq('user_id', me);
        } else {
          await db.from(table).insert({'post_id': id});
        }
        cursor = null;
        await load();
      });
  Future<void> relation(String table, String id, Set<String> values) =>
      act(() async {
        final owner = table == 'followers' ? 'follower_id' : 'owner_id',
            target = table == 'followers' ? 'followed_id' : 'user_id';
        if (values.contains(id)) {
          await db.from(table).delete().eq(owner, me).eq(target, id);
        } else {
          await db.from(table).insert({owner: me, target: id});
        }
        cursor = null;
        await load();
      });
  Future<void> postAction(String action, Map<String, dynamic> post) async {
    final id = post['id'] as String;
    if (action == 'edit' || action == 'report') {
      final value = await showDialog<String>(
        context: context,
        builder: (c) {
          String text = action == 'edit' ? post['body'] : '';
          return AlertDialog(
            title: Text(action == 'edit' ? 'Edit post' : 'Report post'),
            content: TextFormField(
              initialValue: text,
              maxLines: 4,
              onChanged: (v) => text = v,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, text),
                child: const Text('Submit'),
              ),
            ],
          );
        },
      );
      if (value == null || value.trim().isEmpty) return;
      await act(() async {
        if (action == 'edit') {
          await db.from('posts').update({'body': value.trim()}).eq('id', id);
        } else {
          await db.from('social_reports').insert({
            'post_id': id,
            'reason': value.trim(),
          });
        }
        cursor = null;
        await load();
      });
    } else if (action == 'delete') {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete your post?'),
          content: const Text(
            'Replies and engagement for this post will also be removed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (yes == true) {
        await act(() async {
          await db.from('posts').delete().eq('id', id);
          final media = (post['post_media'] as List? ?? [])
              .map((m) => m['path'] as String)
              .toList();
          if (media.isNotEmpty) {
            try {
              await db.storage.from('social-media').remove(media);
            } catch (_) {
              /* A private orphan can be removed by the owner later. */
            }
          }

          cursor = null;
          await load();
        });
      }
    } else if (action == 'repost') {
      await act(() async {
        await db.from('posts').insert({
          'body': 'Reposted',
          'quote_id': id,
          'visibility': 'public',
        });
        cursor = null;
        await load();
      });
    } else if (action == 'mute') {
      await relation('muted_users', post['author_id'], muted);
    } else if (action == 'block') {
      await relation('blocked_users', post['author_id'], blocked);
    }
  }

  Future<void> pickImage() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
    );
    if (!mounted || picked == null) return;
    final file = picked.files.single;
    if (file.bytes == null || file.size > 5 * 1024 * 1024) {
      setState(() => error = 'Choose an image smaller than 5 MB.');
      return;
    }
    setState(() => image = file);
  }

  Widget composer() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (parent != null || quote != null)
        ListTile(
          title: Text(parent != null ? 'Replying to a post' : 'Quoting a post'),
          trailing: IconButton(
            onPressed: () => setState(() {
              parent = null;
              quote = null;
            }),
            icon: const Icon(LucideIcons.x),
          ),
        ),
      TextField(
        controller: draft,
        maxLength: 4000,
        minLines: 2,
        maxLines: 6,
        decoration: const InputDecoration(
          hintText: 'Share an update or start a conversation.',
        ),
      ),
      if (image != null)
        ListTile(
          leading: const Icon(LucideIcons.image),
          title: Text(image!.name),
          trailing: IconButton(
            onPressed: () => setState(() => image = null),
            icon: const Icon(LucideIcons.x),
          ),
        ),
      Row(
        children: [
          IconButton(
            tooltip: 'Attach image',
            onPressed: busy ? null : pickImage,
            icon: const Icon(LucideIcons.imagePlus),
          ),
          Expanded(
            child: DropdownButtonFormField(
              initialValue: visibility,
              items: [
                for (final v in [
                  'public',
                  'followers',
                  'connections',
                  'private',
                ])
                  DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: (v) => setState(() => visibility = v!),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: busy ? null : publish,
            child: const Text('Post'),
          ),
        ],
      ),
      const SizedBox(height: 16),
    ],
  );
  Widget postCard(Map<String, dynamic> p) {
    final id = p['id'] as String, author = p['author_id'] as String;
    final count = (p['post_likes'] as List?)?.firstOrNull?['count'] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                child: Text(
                  name(author).characters.firstOrNull?.toUpperCase() ?? 'V',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name(author),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      p['created_at'].toString().takeDate(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) => postAction(v, p),
                itemBuilder: (_) => [
                  if (author == me) ...[
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ] else ...[
                    const PopupMenuItem(value: 'repost', child: Text('Repost')),
                    const PopupMenuItem(value: 'report', child: Text('Report')),
                    const PopupMenuItem(value: 'mute', child: Text('Mute')),
                    const PopupMenuItem(value: 'block', child: Text('Block')),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (p['parent_id'] != null)
            const Text('Reply', style: TextStyle(fontSize: 12)),
          if (p['quote_id'] != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: p['quoted'] == null
                  ? const Text('Quoted post unavailable')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name(p['quoted']['author_id']),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        SelectableText(p['quoted']['body']),
                      ],
                    ),
            ),

          SelectableText(
            p['body'],
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          for (final media in p['post_media'] as List? ?? [])
            if (mediaUrls[media['path']] case final url?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    height: 240,
                    errorBuilder: (_, _, _) =>
                        const Text('Image unavailable. Refresh to try again.'),
                  ),
                ),
              ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: likes.contains(id) ? 'Unlike' : 'Like',
                onPressed: busy ? null : () => toggle('post_likes', id, likes),
                icon: Icon(
                  LucideIcons.heart,
                  color: likes.contains(id)
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
              Text('$count'),
              IconButton(
                tooltip: 'Reply',
                onPressed: busy
                    ? null
                    : () {
                        setState(() {
                          thread = p;
                          parent = id;
                          quote = null;
                        });
                        reload();
                      },
                icon: const Icon(LucideIcons.messageCircle),
              ),
              IconButton(
                tooltip: 'Share post text',
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: p['body'])),
                icon: const Icon(LucideIcons.share2),
              ),
              IconButton(
                tooltip: 'Quote',
                onPressed: () => setState(() {
                  quote = id;
                  parent = null;
                }),
                icon: const Icon(LucideIcons.repeat2),
              ),
              IconButton(
                tooltip: saved.contains(id) ? 'Remove bookmark' : 'Bookmark',
                onPressed: busy ? null : () => toggle('bookmarks', id, saved),
                icon: Icon(
                  LucideIcons.bookmark,
                  color: saved.contains(id)
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
            ],
          ),
          const Divider(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    if (widget.db?.auth.currentUser == null) {
      return const Center(child: Text('Sign in to join Veyra.'));
    }
    final page = widget.page;
    return Material(
      color: Theme.of(c).scaffoldBackgroundColor,
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(switch (page) {
                              'home' => 'Home',
                              'create' => 'Create post',
                              'explore' => 'Explore',
                              'notifications' => 'Notifications',
                              'bookmarks' => 'Bookmarks',
                              _ => 'Your posts',
                            }, style: Theme.of(c).textTheme.headlineSmall),
                          ),
                          if (widget.onProfile != null)
                            IconButton(
                              tooltip: 'Profile menu',
                              onPressed: widget.onProfile,
                              icon: const Icon(LucideIcons.userRound),
                            ),
                          if (page == 'home')
                            IconButton(
                              tooltip: 'Notifications',
                              onPressed: () =>
                                  GoRouter.of(context).go('/notifications'),
                              icon: const Icon(LucideIcons.bell),
                            ),
                          IconButton(
                            tooltip: 'Refresh',
                            onPressed: busy ? null : reload,
                            icon: const Icon(LucideIcons.refreshCw),
                          ),
                        ],
                      ),
                      if (busy) const LinearProgressIndicator(),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            error!,
                            style: TextStyle(
                              color: Theme.of(c).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                      if (thread != null) ...[
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () {
                                  setState(() {
                                    thread = null;
                                    parent = null;
                                    quote = null;
                                  });
                                  reload();
                                },
                          icon: const Icon(LucideIcons.arrowLeft),
                          label: const Text('Back to posts'),
                        ),
                        postCard(thread!),
                        Text(
                          'Replies',
                          style: Theme.of(c).textTheme.titleLarge,
                        ),
                      ],
                      if (thread == null && page == 'home')
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final v in ['Discover', 'Following'])
                              ChoiceChip(
                                label: Text(v),
                                selected: filter == v,
                                onSelected: busy
                                    ? null
                                    : (_) {
                                        setState(() => filter = v);
                                        reload();
                                      },
                              ),
                          ],
                        ),
                      if (page == 'create' ||
                          page == 'home' ||
                          parent != null ||
                          quote != null)
                        composer(),
                      if (thread == null && page == 'explore') ...[
                        TextField(
                          controller: search,
                          onSubmitted: (_) => reload(),
                          decoration: InputDecoration(
                            hintText: 'Search people, posts or #hashtags',
                            suffixIcon: IconButton(
                              onPressed: reload,
                              icon: const Icon(LucideIcons.search),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (trending.isNotEmpty) ...[
                          Text(
                            'Trending in recent posts',
                            style: Theme.of(c).textTheme.titleMedium,
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final topic in trending)
                                ActionChip(
                                  label: Text(topic),
                                  onPressed: busy
                                      ? null
                                      : () {
                                          search.text = topic;
                                          reload();
                                        },
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text('People', style: Theme.of(c).textTheme.titleLarge),
                        for (final p in people.where(
                          (p) =>
                              p['id'] != me &&
                              ('${p['display_name']} ${p['username']}'
                                  .toLowerCase()
                                  .contains(search.text.toLowerCase())),
                        ))
                          ListTile(
                            title: Text(p['display_name'] ?? 'Veyra member'),
                            subtitle: Text('@${p['username']}'),
                            trailing: OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => relation(
                                      'followers',
                                      p['id'],
                                      following,
                                    ),
                              child: Text(
                                following.contains(p['id'])
                                    ? 'Following'
                                    : 'Follow',
                              ),
                            ),
                          ),
                        if (blocked.isNotEmpty || muted.isNotEmpty) ...[
                          const Divider(),
                          Text(
                            'Muted and blocked accounts',
                            style: Theme.of(c).textTheme.titleMedium,
                          ),
                          for (final id in muted)
                            ListTile(
                              title: Text(name(id)),
                              trailing: TextButton(
                                onPressed: busy
                                    ? null
                                    : () => relation('muted_users', id, muted),
                                child: const Text('Unmute'),
                              ),
                            ),
                          for (final id in blocked)
                            ListTile(
                              title: Text(
                                'Blocked account · ${id.substring(0, 8)}',
                              ),
                              trailing: TextButton(
                                onPressed: busy
                                    ? null
                                    : () => relation(
                                        'blocked_users',
                                        id,
                                        blocked,
                                      ),
                                child: const Text('Unblock'),
                              ),
                            ),
                        ],
                        const Divider(),
                        Text('Posts', style: Theme.of(c).textTheme.titleLarge),
                      ],
                      if (page == 'notifications') ...[
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => act(() async {
                                  await db
                                      .from('social_notifications')
                                      .update({
                                        'read_at': DateTime.now()
                                            .toUtc()
                                            .toIso8601String(),
                                      })
                                      .eq('recipient_id', me)
                                      .isFilter('read_at', null);
                                  await load();
                                }),
                          child: const Text('Mark all as read'),
                        ),
                        for (final n in alerts)
                          ListTile(
                            leading: Icon(
                              n['read_at'] == null
                                  ? LucideIcons.bellDot
                                  : LucideIcons.bell,
                            ),
                            title: Text('${name(n['actor_id'])} ${n['kind']}'),
                            subtitle: Text(
                              n['created_at'].toString().takeDate(),
                            ),
                          ),
                        if (alerts.isEmpty && !busy)
                          const Text('No notifications yet.'),
                      ] else ...[
                        for (final p in posts) postCard(p),
                        if (posts.isEmpty && !busy)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('No posts yet.'),
                          ),
                        if (more && posts.isNotEmpty)
                          TextButton(
                            onPressed: busy ? null : () => act(load),
                            child: const Text('Earlier posts'),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  String takeDate() => length >= 10 ? substring(0, 10) : this;
}
