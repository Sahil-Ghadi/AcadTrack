import 'dart:convert';

import 'package:acadtrack_mobile/core/services/api_client.dart';
import 'package:acadtrack_mobile/features/student/student_streaks_screen.dart';
import 'package:acadtrack_mobile/features/student/streak_emblem.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('The flame settles and respects reduced motion', (tester) async {
    Future<void> show(int sessions, {bool reduced = false}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Center(child: StreakEmblem(sessions: sessions, size: 80)),
        ),
      );
    }

    await show(3);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    await show(4, reduced: true);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await show(0);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final theme in [ThemeData.light(), ThemeData.dark()]) {
    testWidgets('Streak screen shows private progress in ${theme.brightness}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      int requests = 0;
      final api = ApiClient(
        httpClient: MockClient((request) async {
          expect(request.url.path, '/api/reports/my-streaks');
          requests++;
          return http.Response(
            jsonEncode({
              'current_lecture_streak': 7,
              'longest_lecture_streak': 12,
              'current_daily_streak': 2,
              'finalized_sessions': 31,
              'next_milestone': 25,
              'achievements': [
                5,
                10,
                25,
                50,
                100,
              ].map((n) => {'sessions': n, 'earned': n <= 10}).toList(),
              'week': List.generate(
                7,
                (i) => {
                  'date': DateTime(
                    2026,
                    11,
                    30 + i,
                  ).toIso8601String().split('T').first,
                  'upcoming': i > 4,
                  'present': i == 0 ? 4 : 0,
                  'absent': i == 1 ? 1 : 0,
                  'pending': i == 2 ? 1 : 0,
                },
              ),
              'subjects': [
                {
                  'subject_code': 'EC101',
                  'subject_name': 'Electronics',
                  'current_streak': 7,
                  'longest_streak': 12,
                },
              ],
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: StudentStreakCard(
                streaks: null,
                loading: false,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudentStreaksScreen(api: api),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Attendance streak'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(find.text('12 personal best'), findsOneWidget);
      expect(find.text('2 full teaching days in a row'), findsOneWidget);
      expect(find.text('4 attended · 1 absent · 1 pending'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('EC101 · Electronics'), 100);
      expect(
        find.text('7 of 25 sessions towards your next milestone'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
