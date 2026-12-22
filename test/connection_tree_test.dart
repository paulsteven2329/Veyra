import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veyra/core/design_system/connection_tree.dart';
import 'package:veyra/core/models/connection_match.dart';

void main() {
  final mine = ConnectionMatch.keywords('Working with Flutter and AI');
  test('Jaccard ranks unique bio keywords and handles missing data', () {
    final match = ConnectionMatch.compare(
      mine,
      'AI AI flutter design',
      '2026-05-02T00:00:00Z',
    );
    expect(match.score, closeTo(2 / 3, .001));
    expect(match.accepted!.toUtc(), DateTime.utc(2026, 5, 2));
    expect(
      ConnectionMatch.compare(mine, 'Working with teams', 'bad date').topic,
      isNull,
    );
    expect(ConnectionMatch.compare({}, '', null).score, 0);
  });
  testWidgets(
    'Profile separates shared terms from newest and keeps every contact',
    (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0), (880.0, 1.0)]) {
        t.view.physicalSize = Size(width, 840);
        TreeNode node(String name, String bio, String? date) => TreeNode(
          name,
          () {},
          match: ConnectionMatch.compare(mine, bio, date),
        );
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConnectionTree(
                    name: 'Alex Morgan',
                    nodes: [
                      node('Mira Sen', 'AI design', null),
                      node('Priya Shah', 'Design', '2026-03-10'),
                      node('Jin Sun', 'AI Flutter', '2026-01-10'),
                      node('Rahul Jain', '', '2026-12-12'),
                      node('An unusually long professional name', '', null),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        Offset at(String label) => t.getCenter(find.text(label));
        expect(at('Jin Sun').dx, lessThan(at('You').dx));
        expect(at('Rahul Jain').dx, greaterThan(width / 2));
        expect(at('Jin Sun').dy, lessThan(at('Mira Sen').dy));
        expect(at('Priya Shah').dy, greaterThan(at('Rahul Jain').dy));
        expect(
          at('An unusually long professional name').dy,
          greaterThan(at('Priya Shah').dy),
        );
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets('Large networks stay compact and all people remain reachable', (
    t,
  ) async {
    var chosen = -1;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConnectionTree(
              name: 'Alex',
              nodes: [
                for (var i = 10; i < 60; i++)
                  TreeNode('Person $i', () => chosen = i),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(ConnectionTree)).height, lessThan(280));
    expect(find.text('Person 13'), findsNothing);
    await t.tap(find.text('All'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Person 59'),
      180,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Person 59'));
    expect(chosen, 59);
    await t.tap(find.text('Tree'));
    await t.pumpAndSettle();
    expect(find.text('Person 10'), findsOneWidget);
  });
}
