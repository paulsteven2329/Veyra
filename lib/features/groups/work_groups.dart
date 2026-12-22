import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../chat/data/repositories/supabase_chat_repository.dart';

typedef _Row = Map<String, dynamic>;
const _kinds = {
  'message': 'Message',
  'decision': 'Decision',
  'next': 'Next step',
};

class WorkGroups extends StatefulWidget {
  const WorkGroups(this.repo, {super.key});
  final SupabaseChatRepository repo;
  @override
  State<WorkGroups> createState() => _Groups();
}

class _Groups extends State<WorkGroups> {
  final input = TextEditingController();
  final title = TextEditingController();
  late final people = widget.repo.watchDiscoverableUsers();
  late final actor = widget.repo.me;
  List<_Row> rooms = [], members = [], posts = [];
  _Row? room;
  String? filter, error;
  String kind = 'message';
  String nonce = const Uuid().v4();
  bool busy = false, loading = true, roster = false, more = false;
  int epoch = 0;
  Timer? timer;
  bool get owner => room?['owner'] == actor;
  bool visible = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    if (active == visible) return;
    visible = active;
    if (!active) {
      timer?.cancel();
      return;
    }
    if (!busy) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    title.dispose();
    input.dispose();
    super.dispose();
  }

  Future<dynamic> call(String op, [_Row params = const {}]) async {
    return widget.repo.workGroup(actor, {
      'op': op,
      if (room != null) 'gid': room!['id'],
      ...params,
    });
  }

  void reset(_Row? next) {
    epoch++;
    room = next;
    filter = null;
    posts = [];
    members = [];
    roster = false;
    loading = true;
    input.clear();
    kind = 'message';
    nonce = const Uuid().v4();
  }

  Future<void> refresh({bool older = false}) async {
    timer?.cancel();
    final serial = ++epoch;
    try {
      final value = room == null
          ? await call('list')
          : await call('read', {
              'category': filter,
              if (older) 'before_seq': posts.last['seq'],
            });
      if (!mounted || serial != epoch) return;
      if (room == null) {
        rooms = List<_Row>.from(value);
      } else {
        members = List<_Row>.from(value['members']);
        final batch = List<_Row>.from(value['posts']);
        if (older || posts.isEmpty || batch.length < 50) {
          more = batch.length == 50;
        }
        if (older) {
          posts.addAll(batch);
        } else {
          final overlap = batch.isEmpty
              ? -1
              : posts.indexWhere((p) => p['seq'] == batch.last['seq']);
          posts = [...batch, if (overlap >= 0) ...posts.skip(overlap + 1)];
          if (overlap < 0) more = batch.length == 50;
        }
      }
      error = null;
    } catch (e) {
      if (!mounted || serial != epoch) return;
      if (e is PostgrestException && e.code == '42501') {
        reset(null);
        rooms = [];
      }
      error = e is PostgrestException && e.code == 'PGRST202'
          ? 'Groups need the Supabase work_groups.sql update.'
          : 'Cannot refresh groups. Check access and connection.';
    }
    if (!mounted) return;
    setState(() => loading = false);
    if (error == null && visible) {
      timer = Timer.periodic(Duration(seconds: room == null ? 30 : 8), (_) {
        if (!mounted || busy) return;
        if (visible &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          refresh();
        }
      });
    }
  }

  Future<void> act(String op, [_Row args = const {}]) async {
    if (busy) return;
    timer?.cancel();
    epoch++;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await call(op, args);
      if (!mounted) return;
      if (op == 'create') {
        reset({'title': title.text.trim(), 'id': value, 'owner': actor});
        title.clear();
        roster = true;
      }
      if (op == 'leave') {
        reset(null);
      }
      if (op == 'post') {
        input.clear();
        nonce = const Uuid().v4();
        if (filter != kind) {
          filter = null;
          posts = [];
        }
      }
      await refresh();
    } catch (e) {
      if (mounted) {
        if (e is PostgrestException && e.code == "42501") {
          reset(null);
          await refresh();
          if (!mounted) return;
        }
        setState(
          () => error =
              'Could not save. Check membership or refresh and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void open(_Row? r) {
    if (busy) return;
    setState(() => reset(r));
    refresh();
  }

  Future<void> confirmExit([_Row? member]) async {
    final id = room!['id'];
    final action = member == null ? 'Leave group' : 'Remove member';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('$action?'),
        content: Text(
          member == null
              ? 'Your posts stay in the group. You will need a new invitation to return.'
              : '${member["name"] ?? "This member"} will lose access. Earlier posts stay in the group.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (ok == true && mounted && room?['id'] == id) {
      if (member == null) {
        await act('leave');
      } else {
        await act('remove', {'target': member['id']});
      }
    }
  }

  Widget directory() => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Work groups', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Invite connections to a private discussion. Keep decisions and next steps easy to find.',
      ),
      const SizedBox(height: 20),
      TextField(
        controller: title,
        maxLength: 70,
        enabled: !busy,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'New group name',
          border: OutlineInputBorder(),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          icon: const Icon(LucideIcons.plus, size: 16),
          onPressed: busy || title.text.trim().isEmpty
              ? null
              : () => act('create', {'content': title.text.trim()}),
          label: const Text('Create group'),
        ),
      ),
      const Divider(height: 36),
      if (rooms.isEmpty && !loading && error == null)
        const Text(
          'No groups yet. Create one or refresh to check invitations.',
        ),
      for (final r in rooms)
        if (r['joined'] == true)
          ListTile(
            leading: const Icon(LucideIcons.users),
            title: Text(r['title']),
            subtitle: Text(
              r['owner'] == actor
                  ? 'You own this group'
                  : 'Hosted by ${r["host"] ?? "a connection"}',
            ),
            onTap: () => open(r),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r['title'],
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${r["host"] ?? "A connection"} invited you. Joining reveals your name to members and gives you access to group history.',
                  ),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => act('leave', {'gid': r['id']}),
                        child: const Text('Decline'),
                      ),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () => act('join', {'gid': r['id']}),
                        child: const Text('Accept'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    ],
  );
  Widget memberList() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Members can read all group history, including earlier posts. Only the owner can invite or remove people.',
      ),
      for (final m in members)
        ListTile(
          title: Text(m['name'] ?? 'Member'),
          subtitle: Text(
            m['id'] == room!['owner']
                ? 'Owner'
                : m['joined']
                ? 'Member'
                : 'Invited',
          ),
          trailing: owner && m['id'] != actor
              ? TextButton(
                  onPressed: busy
                      ? null
                      : () => m['joined']
                            ? confirmExit(m)
                            : act('remove', {'target': m['id']}),
                  child: Text(m['joined'] ? 'Remove' : 'Cancel invite'),
                )
              : null,
        ),
      const Divider(),
      if (owner)
        StreamBuilder(
          stream: people,
          builder: (c, s) {
            if (s.hasError) return const Text('Connections unavailable');
            if (!s.hasData) return const LinearProgressIndicator();
            final eligible = s.data!.where(
              (p) =>
                  p.connectionState == UserConnectionStatus.connected &&
                  !members.any((m) => m['id'] == p.id),
            );
            return Column(
              children: [
                const ListTile(title: Text('Invite connections')),
                if (eligible.isEmpty)
                  const Text('No more connections to invite.'),
                for (final p in eligible)
                  ListTile(
                    title: Text(p.name),
                    subtitle: Text(p.username),
                    trailing: OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => act('invite', {'target': p.id}),
                      child: const Text('Invite'),
                    ),
                  ),
              ],
            );
          },
        )
      else
        TextButton(
          onPressed: busy ? null : () => confirmExit(),
          child: const Text('Leave group'),
        ),
    ],
  );
  Widget thread() => Column(
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final option in <String?, String>{
              null: 'All',
              'decision': 'Decisions',
              'next': 'Next steps',
            }.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(option.value),
                  selected: filter == option.key,
                  onSelected: busy
                      ? null
                      : (_) {
                          setState(() {
                            filter = option.key;
                            posts = [];
                            loading = true;
                          });
                          refresh();
                        },
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: posts.isEmpty
            ? Center(
                child: Text(
                  loading
                      ? 'Loading…'
                      : 'No posts yet. Use + to share a decision or next step.',
                ),
              )
            : ListView.builder(
                key: ValueKey(filter),
                reverse: true,
                itemCount: posts.length + (more ? 1 : 0),
                padding: const EdgeInsets.all(12),
                itemBuilder: (c, i) {
                  if (i == posts.length) {
                    return TextButton(
                      onPressed: busy ? null : () => refresh(older: true),
                      child: const Text('Earlier posts'),
                    );
                  }
                  final p = posts[i],
                      mine = p['author'] == actor,
                      time = DateTime.parse(p['sent']).toLocal();
                  return Align(
                    alignment: mine
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(c).width * .76,
                      ),
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: mine
                            ? Theme.of(c).colorScheme.secondaryContainer
                            : Theme.of(c).colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${mine ? "You" : p["name"] ?? "Former member"} · ${MaterialLocalizations.of(c).formatShortDate(time)}  ${TimeOfDay.fromDateTime(time).format(c)}',
                            style: Theme.of(c).textTheme.labelSmall,
                          ),
                          if (p['kind'] != 'message')
                            Text(
                              _kinds[p['kind']]!,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          SelectableText(p['body']),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
      Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            PopupMenuButton<String>(
              tooltip: 'Post type',
              enabled: !busy,
              initialValue: kind,
              onSelected: (v) => setState(() {
                kind = v;
                nonce = const Uuid().v4();
              }),
              itemBuilder: (_) => [
                for (final e in _kinds.entries)
                  PopupMenuItem(value: e.key, child: Text(e.value)),
              ],
              icon: Icon(
                kind == 'decision'
                    ? LucideIcons.bookmark
                    : kind == 'next'
                    ? LucideIcons.listChecks
                    : LucideIcons.plus,
              ),
            ),
            Expanded(
              child: TextField(
                enabled: !busy,
                controller: input,
                minLines: 1,
                maxLines: 4,
                maxLength: 4000,
                onChanged: (_) => setState(() => nonce = const Uuid().v4()),
                decoration: InputDecoration(
                  hintText: _kinds[kind],
                  counterText: '',
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Send',
              icon: const Icon(LucideIcons.send),
              onPressed: busy || input.text.trim().isEmpty
                  ? null
                  : () => act('post', {
                      'content': input.text.trim(),
                      'category': kind,
                      'request_id': nonce,
                    }),
            ),
          ],
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext c) => Material(
    color: Colors.transparent,
    child: Column(
      children: [
        Row(
          children: [
            if (room != null)
              IconButton(
                tooltip: 'All groups',
                icon: const Icon(LucideIcons.arrowLeft),
                onPressed: busy ? null : () => open(null),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  room?['title'] ?? 'Spaces',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(c).textTheme.titleLarge,
                ),
              ),
            ),
            if (room != null)
              IconButton(
                tooltip: roster ? 'Discussion' : 'Group members',
                icon: Icon(
                  roster ? LucideIcons.messagesSquare : LucideIcons.users,
                ),
                onPressed: () => setState(() => roster = !roster),
              ),
            IconButton(
              tooltip: 'Refresh groups',
              onPressed: busy ? null : () => refresh(),
              icon: const Icon(LucideIcons.refreshCw, size: 19),
            ),
          ],
        ),
        if (busy || loading) const LinearProgressIndicator(),
        if (error != null)
          Text(error!, style: TextStyle(color: Theme.of(c).colorScheme.error)),
        Expanded(
          child: room == null
              ? directory()
              : roster
              ? memberList()
              : thread(),
        ),
      ],
    ),
  );
}
