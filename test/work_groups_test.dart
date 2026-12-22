import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veyra/features/groups/work_groups.dart';
import 'package:veyra/core/design_system/connection_tree.dart';
import 'package:veyra/features/chat/data/repositories/supabase_chat_repository.dart';

class GroupRepo extends Fake implements SupabaseChatRepository {
  @override
  String get me => 'owner';
  final calls = <Map<String, dynamic>>[];
  @override
  Stream<List<DiscoverableUser>> watchDiscoverableUsers() => Stream.value([
    for (final status in UserConnectionStatus.values)
      DiscoverableUser(
        id: status.name,
        name: 'Person ${status.name}',
        username: status.name,
        picture: '',
        connectionState: status,
        connectionId: null,
      ),
  ]);
  @override
  Future<dynamic> workGroup(String actor, Map<String, dynamic> params) async {
    calls.add(params);
    return switch (params['op']) {
      'list' => <Map<String, dynamic>>[],
      'create' => 'group1',
      'read' => {
        'members': <Map<String, dynamic>>[
          {'id': me, 'name': 'Owner', 'joined': true},
        ],
        'posts': <Map<String, dynamic>>[
          for (final p in calls.where((p) => p['op'] == 'post'))
            {
              'kind': p['category'],
              'body': p['content'],
              'author': me,
              'seq': 1,
              'sent': '2026-12-20T12:00:00Z',
            },
        ],
      },
      _ => true,
    };
  }
}

void main() {
  testWidgets('Profile tree includes each connection and opens a branch', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    var opened = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectionTree(
            name: 'Alex',
            nodes: [
              TreeNode('An unusually long professional display name', () {}),
              TreeNode('Rahul', () {
                opened = true;
              }),
            ],
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Alex · You'), findsOneWidget);
    expect(find.text('Connections · 2'), findsOneWidget);
    await t.tap(find.text('Rahul'));
    expect(opened, isTrue);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'Group creation, connected-only invitations, decision and filter',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 750);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final repo = GroupRepo();
      await t.pumpWidget(MaterialApp(home: Scaffold(body: WorkGroups(repo))));
      await t.pumpAndSettle();
      Future<void> press(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.enterText(find.byType(TextField), 'Build team');
      await t.pump();
      await press(find.text('Create group'));
      expect(find.text('Person incoming'), findsNothing);
      expect(find.text('Person connected'), findsOneWidget);
      await press(find.text('Invite'));
      expect(
        repo.calls.where((r) => r['op'] == 'invite').single['target'],
        'connected',
      );
      await press(find.byTooltip('Discussion'));
      await press(find.byTooltip('Post type'));
      await press(find.text('Decision'));
      await t.enterText(find.byType(TextField), 'Ship Friday');
      await t.pump();
      await press(find.byTooltip('Send'));
      expect(
        repo.calls.where((r) => r['op'] == 'post').single['category'],
        'decision',
      );
      await press(find.text('Decisions'));
      expect(repo.calls.last['category'], 'decision');
      expect(find.text('Ship Friday'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
