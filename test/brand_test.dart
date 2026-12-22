import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/core/design_system/brand.dart';

void main() {
  testWidgets(
    'The launch wave settles before routing and respects reduced motion',
    (tester) async {
      Future<void> show({required bool reduced, bool active = false}) =>
          tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Center(
                child: VeyraWave(
                  tile: true,
                  intro: true,
                  active: active,
                  width: 80,
                  color: const Color(0xffffffff),
                ),
              ),
            ),
          );
      double phase() =>
          (tester.widget<CustomPaint>(find.byType(CustomPaint)).painter!
                  as WavePainter)
              .phase
              .value;
      await show(reduced: false);
      expect(phase(), 0);
      await tester.pump(const Duration(milliseconds: 310));
      expect(phase(), closeTo(Curves.easeInOutCubic.transform(.5), .001));
      await tester.pump(const Duration(milliseconds: 320));
      expect(phase(), 1);
      await show(reduced: false, active: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(phase(), inExclusiveRange(0, 1));
      await show(reduced: true, active: true);
      await tester.pumpAndSettle();
      expect(phase(), 0);
    },
  );
}
