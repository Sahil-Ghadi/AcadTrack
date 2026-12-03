import 'package:acadtrack_mobile/core/widgets/reference_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Shared dashboard header wraps on a narrow faculty screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: HeroLimeCard(
                overline: "Today's Lectures • 2026-12-03",
                badgeText: 'AY 2026-2027 • Odd Sem',
                primaryValue: '12',
                primaryUnit: 'sessions',
                secondaryCaption: '12 locked & held',
                progress: 1,
                footerStats: [
                  HeroFooterStat(label: 'Open', value: '0 left'),
                  HeroFooterStat(label: 'Locked', value: '12 held'),
                  HeroFooterStat(label: 'Subjects', value: '6 assigned'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("TODAY'S LECTURES • 2026-12-03"), findsOneWidget);
    expect(find.text('AY 2026-2027 • Odd Sem'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
