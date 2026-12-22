import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veyra/core/design_system/connection_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
    await (FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(
          rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
        ))
        .load();
  });
  testWidgets(
    'Tapping an initial uses the connection id and the center opens Connect',
    (t) async {
      var chosen = '';
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConnectionMap(
              contacts: const [
                (id: 'one', name: 'Mira Sen', unread: true),
                (id: 'two', name: 'Manish Sharma', unread: false),
              ],
              openChat: (id) => chosen = id,
              openAll: () => chosen = 'all',
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Open chat with Manish Sharma'));
      expect(chosen, 'two');
      await t.tap(find.bySemanticsLabel('Open all connections'));
      expect(chosen, 'all');
    },
  );
}
