import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:acadtrack_mobile/core/services/api_client.dart';
import 'package:acadtrack_mobile/main.dart';
import 'package:acadtrack_mobile/core/widgets/reference_widgets.dart';

http.Client _createMockAcadTrackClient({List<String>? requests}) {
  return MockClient((request) async {
    final path = request.url.path;
    requests?.add(path);
    if (path == '/api/institution/settings') {
      return http.Response('{"attendance_threshold":75}', 200);
    }

    if (path == '/health') {
      return http.Response(
        jsonEncode({'status': 'ok', 'service': 'acadtrack-api'}),
        200,
      );
    }

    if (path == '/api/auth/login') {
      final body = jsonDecode(request.body) as Map;
      final email = body['email'].toString();
      final role = (email.startsWith('faculty') ||
              email == 'manisha.gaonkar@acadtrack.test')
          ? 'faculty'
          : (email.startsWith('hod')
              ? 'dept_admin'
              : (email.startsWith('admin') ? 'college_admin' : 'student'));
      return http.Response(
        jsonEncode({
          'token': 'test-jwt-token',
          'user': {
            'id': 1,
            'email': email,
            'role': role,
            'collegeId': 1,
            'departmentId': 1,
          },
        }),
        200,
      );
    }

    if (path == '/api/institution/academic-terms/current') {
      return http.Response(
        jsonEncode({
          'id': 1,
          'academic_year': '2026-2027',
          'term_type': 'odd',
          'start_date': '2026-07-01',
          'end_date': '2026-11-30',
          'is_current': true,
        }),
        200,
      );
    }

    if (path == '/api/reports/my-report') {
      return http.Response(
        jsonEncode({
          'student': {
            'id': 10,
            'roll_no': '24B-CO-049',
            'full_name': 'Sahil Ghadi',
            'admission_year': 2024,
            'section_id': 1,
            'section_name': 'A',
            'lab_group_name': 'A1',
            'program_name': 'Computer Engineering',
            'department_name': 'Computer Engineering',
          },
          'subjects': [
            {
              'subject_assignment_id': 101,
              'subject_id': 1,
              'subject_code': 'CO501',
              'subject_name': 'Database Management Systems',
              'subject_type': 'theory',
              'is_elective': false,
              'max_it_marks': 20,
              'max_assignment_marks': 10,
              'faculty_name': 'Dr. Meera Kulkarni',
              'total_lectures': '20',
              'present_count': '17',
              'attendance_pct': '85.00',
              'attendance_threshold': '75.00',
              'is_eligible': true,
              'it1': '18.00',
              'it2': '17.00',
              'it3': null,
              'assignment': '9.00',
            },
          ],
        }),
        200,
      );
    }

    if (path == '/api/timetable/slots') {
      return http.Response(
        jsonEncode([
          {
            'id': 1,
            'subject_assignment_id': 101,
            'faculty_id': 1,
            'term_id': 1,
            'day_of_week': DateTime.now().weekday,
            'period_no': 1,
            'start_time': '09:00:00',
            'end_time': '10:00:00',
            'room': 'R204',
            'subject_code': 'CO501',
            'subject_name': 'Database Management Systems',
            'subject_type': 'theory',
            'section_id': 1,
            'section_name': 'A',
            'lab_group_name': null,
            'faculty_name': 'Dr. Meera Kulkarni',
            'department_name': 'Computer Engineering',
          },
        ]),
        200,
      );
    }

    if (path == '/api/academic/assignments') {
      return http.Response(
        jsonEncode([
          {
            'id': 101,
            'subject_id': 1,
            'faculty_id': 1,
            'section_id': 1,
            'lab_group_id': null,
            'term_id': 1,
            'subject_code': 'CO501',
            'subject_name': 'Database Management Systems',
            'subject_type': 'theory',
            'is_elective': false,
            'max_it_marks': 20,
            'max_assignment_marks': 10,
            'faculty_name': 'Dr. Meera Kulkarni',
            'section_name': 'A',
            'lab_group_name': null,
            'academic_year': '2026-2027',
            'term_type': 'odd',
            'department_name': 'Computer Engineering',
          },
        ]),
        200,
      );
    }

    if (path == '/api/attendance/my-lectures') {
      return http.Response(
        jsonEncode([
          {
            'id': 501,
            'timetable_slot_id': 1,
            'session_date': '2026-10-05',
            'status': 'scheduled',
            'is_locked': false,
            'period_no': 1,
            'start_time': '09:00:00',
            'end_time': '10:00:00',
            'room': 'R204',
            'subject_assignment_id': 101,
            'subject_id': 1,
            'subject_code': 'CO501',
            'subject_name': 'Database Management Systems',
            'subject_type': 'theory',
            'is_elective': false,
            'section_id': 1,
            'section_name': 'A',
            'lab_group_name': null,
            'attendance_count': '0',
            'present_count': '0',
          },
        ]),
        200,
      );
    }

    if (path == '/api/attendance/sessions/501/students') {
      return http.Response(
        jsonEncode({
          'session': {
            'id': 501,
            'timetable_slot_id': 1,
            'session_date': '2026-10-05',
            'status': 'scheduled',
            'is_locked': false,
            'period_no': 1,
            'start_time': '09:00:00',
            'end_time': '10:00:00',
            'room': 'R204',
            'subject_assignment_id': 101,
            'subject_id': 1,
            'subject_code': 'CO501',
            'subject_name': 'Database Management Systems',
            'subject_type': 'theory',
            'is_elective': false,
            'section_id': 1,
            'section_name': 'A',
            'lab_group_name': null,
            'attendance_count': '0',
            'present_count': '0',
          },
          'students': [
            {
              'id': 10,
              'roll_no': '24B-CO-049',
              'full_name': 'Sahil Ghadi',
              'lab_group_name': 'A1',
              'attendance_status': null,
            },
          ],
        }),
        200,
      );
    }

    if (path == '/api/marks/assignments/101') {
      return http.Response(
        jsonEncode({
          'assignment': {
            'id': 101,
            'subject_id': 1,
            'faculty_id': 1,
            'section_id': 1,
            'lab_group_id': null,
            'term_id': 1,
            'subject_code': 'CO501',
            'subject_name': 'Database Management Systems',
            'subject_type': 'theory',
            'is_elective': false,
            'max_it_marks': 20,
            'max_assignment_marks': 10,
            'faculty_name': 'Dr. Meera Kulkarni',
            'section_name': 'A',
            'lab_group_name': null,
            'academic_year': '2026-2027',
            'term_type': 'odd',
            'department_name': 'Computer Engineering',
          },
          'students': [
            {
              'student_id': 10,
              'roll_no': '24B-CO-049',
              'full_name': 'Sahil Ghadi',
              'it1': '18.00',
              'it2': '17.00',
              'it3': null,
              'assignment': '9.00',
            },
          ],
        }),
        200,
      );
    }

    if (path == '/api/reports/assignments/101/stats') {
      return http.Response(
        jsonEncode({
          'assignment': {'max_it_marks': 20, 'max_assignment_marks': 10},
          'totalStudents': 1,
          'eligibleCount': 1,
          'belowThresholdCount': 0,
          'averageAttendancePct': 85.0,
          'distribution': {
            'under50': 0,
            'fiftyTo75': 0,
            'seventyFiveTo85': 0,
            'above85': 1,
          },
          'marksAverages': {
            'it1': 18.0,
            'it2': 17.0,
            'it3': null,
            'assignment': 9.0,
          },
        }),
        200,
      );
    }

    return http.Response('[]', 200);
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Startup splash animates and transitions to minimalistic login',
      (WidgetTester tester) async {
    final api = ApiClient(
      httpClient: _createMockAcadTrackClient(),
      initialBaseUrl: 'http://localhost:5000',
    );
    await api.init();

    await tester.pumpWidget(AcadTrackApp(apiClient: api));
    expect(find.text('ATTENDANCE • MARKS • ELIGIBILITY'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Login screen renders quick role pills and signs into Student flow',
      (WidgetTester tester) async {
    final api = ApiClient(
      httpClient: _createMockAcadTrackClient(),
      initialBaseUrl: 'http://localhost:5000',
    );
    await api.init();

    await tester.pumpWidget(AcadTrackApp(apiClient: api, skipSplash: true));
    await tester.pumpAndSettle();

    expect(find.text('AcadTrack'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Faculty'), findsOneWidget);
    expect(find.text('HOD'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);

    // Tap Sign In
    await tester.ensureVisible(find.text('Sign In to AcadTrack'));
    await tester.tap(find.text('Sign In to AcadTrack'));
    await tester.pumpAndSettle();

    // Verify Student Today dashboard loaded
    expect(find.text('Sahil Ghadi'), findsWidgets);
    expect(find.text('85.0%'), findsWidgets);

    // Scroll to Enrolled Subjects and open Subject Detail screen
    await tester.scrollUntilVisible(
      find.text('Database Management Systems').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Database Management Systems'), findsWidgets);
    await tester.tap(find.text('Database Management Systems').first);
    await tester.pumpAndSettle();

    expect(find.text('What-If Attendance Simulator'), findsOneWidget);
    expect(find.text('18/20'), findsOneWidget);

    // Navigate back & open Dark Insights tab (Right reference screen)
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Subject Attendance'), findsOneWidget);

    // Universal Dark Mode button at the top toggles Dark Mode across the app
    await tester.tap(find.byIcon(Icons.dark_mode_outlined).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.light_mode_rounded), findsWidgets);
  });

  for (final (role, title) in [('dept_admin', 'HOD Workspace,'), ('college_admin', 'Institution Portal,')]) {
    testWidgets('$role keeps the dashboard visible across theme and tab changes', (tester) async {
      SharedPreferences.setMockInitialValues({
        'acadtrack_dark_mode': true,
        'acadtrack_token': 'test',
        'acadtrack_user': jsonEncode({'id': 1, 'role': role, 'collegeId': 1, 'departmentId': 1}),
      });
      final requests = <String>[];
      final api = ApiClient(httpClient: _createMockAcadTrackClient(requests: requests));
      await api.init();
      await tester.pumpWidget(AcadTrackApp(apiClient: api, skipSplash: true));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      final count = requests.length;
      final nav = find.byType(FloatingPillNavBar);
      for (final index in [1, 2, 3, 0]) {
        final items = tester.widget<FloatingPillNavBar>(nav).tabs;
        await tester.tap(find.descendant(of: nav, matching: find.byIcon(items[index].icon)));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.light_mode_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(requests.length, count);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Faculty login opens lectures and attendance sheet',
      (WidgetTester tester) async {
    final requests = <String>[];
    final api = ApiClient(
      httpClient: _createMockAcadTrackClient(requests: requests),
      initialBaseUrl: 'http://localhost:5000',
    );
    await api.init();

    await tester.pumpWidget(AcadTrackApp(apiClient: api, skipSplash: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Faculty'));
    await tester.pump();
    await tester.ensureVisible(find.text('Sign In to AcadTrack'));
    await tester.tap(find.text('Sign In to AcadTrack'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Meera Kulkarni'), findsWidgets);
    expect(requests.where((p) => p.startsWith('/api/marks/') || p.endsWith('/stats')), isEmpty);
    await tester.scrollUntilVisible(
      find.text('Database Management Systems').hitTestable(),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Database Management Systems'), findsWidgets);
    final pos = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final offset = pos.pixels;
    final nav = find.byType(FloatingPillNavBar);
    for (final index in [1, 0, 1, 0]) {
      final icon = tester.widget<FloatingPillNavBar>(nav).tabs[index].icon;
      await tester.tap(find.descendant(of: nav, matching: find.byIcon(icon)));
      await tester.pumpAndSettle();
    }
    expect(pos.pixels, offset);
    expect(requests.where((p) => p.startsWith('/api/marks/')).length, 1);
    await tester.tap(find.text('Database Management Systems').first);
    await tester.pumpAndSettle();

    expect(find.text('Submit & Lock Lecture'), findsOneWidget);
    expect(find.text('Sahil Ghadi'), findsOneWidget);
  });
}
