import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/acadtrack_models.dart';
import '../models/attendance_streaks.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class ApiClient extends ChangeNotifier {
  static const _tokenKey = 'acadtrack_token';
  static const _userKey = 'acadtrack_user';
  static const _baseUrlKey = 'acadtrack_api_base_url';

  final http.Client _http;
  String _baseUrl;
  String? _token;
  AppUser? _user;
  bool _initialized = false;

  ApiClient({http.Client? httpClient, String? initialBaseUrl})
      : _http = httpClient ?? http.Client(),
        _baseUrl = initialBaseUrl ?? defaultBaseUrl();

  static String defaultBaseUrl() {
    return 'http://localhost:5000';
  }

  String get baseUrl => _baseUrl;
  String? get token => _token;
  AppUser? get user => _user;
  bool get isAuthenticated => _token != null && _user != null;
  bool get initialized => _initialized;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_baseUrlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = savedUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    _token = prefs.getString(_tokenKey);
    final rawUser = prefs.getString(_userKey);
    if (rawUser != null) {
      try {
        _user = AppUser.fromJson(
          Map<String, dynamic>.from(jsonDecode(rawUser) as Map),
        );
      } catch (_) {
        _user = null;
        _token = null;
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> setBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) return;
    _baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalized);
    notifyListeners();
  }

  Future<void> _saveAuth(String token, AppUser user) async {
    _token = token;
    _user = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    notifyListeners();
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final h = <String, String>{};
    if (jsonBody) h['Content-Type'] = 'application/json';
    if (_token != null) h['Authorization'] = 'Bearer $_token';
    return h;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    bool expectText = false,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    late http.Response res;
    try {
      final encoded = body != null ? jsonEncode(body) : null;
      switch (method) {
        case 'GET':
          res = await _http
              .get(uri, headers: _headers(jsonBody: false))
              .timeout(const Duration(seconds: 15));
          break;
        case 'POST':
          res = await _http
              .post(uri, headers: _headers(), body: encoded)
              .timeout(const Duration(seconds: 15));
          break;
        case 'PUT':
          res = await _http
              .put(uri, headers: _headers(), body: encoded)
              .timeout(const Duration(seconds: 15));
          break;
        case 'PATCH':
          res = await _http
              .patch(uri, headers: _headers(), body: encoded)
              .timeout(const Duration(seconds: 15));
          break;
        case 'DELETE':
          res = await _http
              .delete(uri, headers: _headers(jsonBody: false))
              .timeout(const Duration(seconds: 15));
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method $method');
      }
    } catch (e) {
      throw ApiException(
        0,
        'Cannot reach AcadTrack API at $_baseUrl. Check that the backend is running.',
      );
    }

    return _decodeResponse(res, expectText: expectText);
  }

  dynamic _decodeResponse(http.Response res, {bool expectText = false}) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String message = 'Request failed (${res.statusCode})';
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map) {
          if (decoded['errors'] is List && (decoded['errors'] as List).isNotEmpty) {
            final first = (decoded['errors'] as List).first;
            if (first is Map && first['message'] != null) {
              message = '${decoded['message'] ?? 'Validation error'}: ${first['message']}';
            }
          } else if (decoded['message'] != null) {
            message = decoded['message'].toString();
          } else if (decoded['detail'] != null) {
            message = decoded['detail'].toString();
          }
        }
      } catch (_) {
        if (res.body.isNotEmpty) message = res.body;
      }
      throw ApiException(res.statusCode, message);
    }

    if (expectText) return res.body;
    if (res.body.trim().isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<String> csvTemplate(String entity, Map<String, String> scope, {bool values = false}) async {
    final path = Uri(path: '/api/import/template/$entity', queryParameters: {
      ...scope, if (values) 'values': '1',
    });
    return await _request('GET', path.toString(), expectText: true) as String;
  }

  Future<Map<String, dynamic>> uploadCsv(String entity, Map<String, String> scope,
      String name, Uint8List bytes, {Map<String, String>? mapping, bool confirm = false, bool skipInvalid = false}) async {
    final action = confirm ? 'execute' : 'preview';
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/import/$action'))
      ..headers.addAll(_headers(jsonBody: false))
      ..fields.addAll({...scope, 'entity_type': entity, if (mapping != null) 'mappings': jsonEncode(mapping),
        if (confirm) 'skip_errors': skipInvalid.toString()})
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: name));
    final res = await http.Response.fromStream(await _http.send(request));
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  // ==================== HEALTH & AUTH ====================

  Future<bool> checkHealth() async {
    try {
      final data = await _request('GET', '/health');
      return data is Map && data['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<AppUser> login(String email, String password) async {
    final data = await _request(
      'POST',
      '/api/auth/login',
      body: {'email': email.trim(), 'password': password},
    ) as Map;

    final token = data['token'].toString();
    final user = AppUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    await _saveAuth(token, user);
    return user;
  }

  Future<AppUser> refreshMe() async {
    final data = await _request('GET', '/api/auth/me') as Map;
    final user = AppUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    if (_token != null) {
      await _saveAuth(_token!, user);
    }
    return user;
  }

  // ==================== SHARED ====================

  Future<AcademicTerm?> getCurrentTerm() async {
    try {
      final data = await _request('GET', '/api/institution/academic-terms/current');
      if (data is Map) {
        return AcademicTerm.fromJson(Map<String, dynamic>.from(data));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<TimetableSlot>> listTimetableSlots({
    int? termId,
    int? departmentId,
    int? sectionId,
    int? dayOfWeek,
  }) async {
    final q = <String, String>{};
    if (termId != null) q['term_id'] = '$termId';
    if (departmentId != null) q['department_id'] = '$departmentId';
    if (sectionId != null) q['section_id'] = '$sectionId';
    if (dayOfWeek != null) q['day_of_week'] = '$dayOfWeek';
    final qs = q.isEmpty ? '' : '?${Uri(queryParameters: q).query}';
    final data = await _request('GET', '/api/timetable/slots$qs') as List;
    return data
        .map((e) => TimetableSlot.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ==================== STUDENT ====================

  Future<StudentReport> getMyReport() async {
    final data = await _request('GET', '/api/reports/my-report') as Map;
    return StudentReport.fromJson(Map<String, dynamic>.from(data));
  }

  Future<AttendanceStreaks> getMyStreaks() async {
    final data = await _request('GET', '/api/reports/my-streaks');
    return AttendanceStreaks.fromJson(data as Map<String, dynamic>);
  }

  // ==================== FACULTY ====================

  Future<List<FacultyLecture>> getFacultyLectures({String? date}) async {
    final qs = date != null ? '?date=$date' : '';
    final data = await _request('GET', '/api/attendance/my-lectures$qs') as List;
    return data
        .map((e) => FacultyLecture.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<({FacultyLecture session, List<SessionStudent> students})>
      getSessionStudents(int sessionId) async {
    final data =
        await _request('GET', '/api/attendance/sessions/$sessionId/students')
            as Map;
    final session = FacultyLecture.fromJson(
      Map<String, dynamic>.from(data['session'] as Map),
    );
    final students = (data['students'] as List? ?? [])
        .map((e) => SessionStudent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return (session: session, students: students);
  }

  Future<String> submitAttendance(
    int sessionId, {
    required List<Map<String, dynamic>> records,
    required bool lock,
  }) async {
    final data = await _request(
      'POST',
      '/api/attendance/sessions/$sessionId/submit',
      body: {'records': records, 'lock': lock},
    ) as Map;
    return (data['message'] ?? 'Attendance saved').toString();
  }

  Future<void> lockLectureSession(int sessionId) async {
    await _request('POST', '/api/attendance/sessions/$sessionId/lock');
  }

  Future<void> cancelLectureSession(int sessionId) async {
    await _request('PATCH', '/api/timetable/sessions/$sessionId/cancel');
  }

  Future<List<SubjectAssignmentItem>> listSubjectAssignments({
    int? departmentId,
    int? sectionId,
  }) async {
    final q = <String, String>{};
    if (departmentId != null) q['department_id'] = '$departmentId';
    if (sectionId != null) q['section_id'] = '$sectionId';
    final qs = q.isEmpty ? '' : '?${Uri(queryParameters: q).query}';
    final data = await _request('GET', '/api/academic/assignments$qs') as List;
    return data
        .map((e) =>
            SubjectAssignmentItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<({SubjectAssignmentItem assignment, List<AssignmentMarksStudent> students})>
      getAssignmentMarks(int assignmentId) async {
    final data =
        await _request('GET', '/api/marks/assignments/$assignmentId') as Map;
    final assign = SubjectAssignmentItem.fromJson(
      Map<String, dynamic>.from(data['assignment'] as Map),
    );
    final students = (data['students'] as List? ?? [])
        .map((e) =>
            AssignmentMarksStudent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return (assignment: assign, students: students);
  }

  Future<String> submitBulkMarks({
    required int subjectAssignmentId,
    required List<Map<String, dynamic>> marks,
  }) async {
    final data = await _request(
      'POST',
      '/api/marks/submit',
      body: {
        'subject_assignment_id': subjectAssignmentId,
        'marks': marks,
      },
    ) as Map;
    return (data['message'] ?? 'Marks saved').toString();
  }

  Future<ClassStats> getClassStats(int assignmentId) async {
    final data =
        await _request('GET', '/api/reports/assignments/$assignmentId/stats')
            as Map;
    return ClassStats.fromJson(Map<String, dynamic>.from(data));
  }

  Future<String> exportAssignmentCsv(int assignmentId) async {
    final text = await _request(
      'GET',
      '/api/reports/assignments/$assignmentId?format=csv',
      expectText: true,
    );
    return text.toString();
  }

  // ==================== DEPT ADMIN & COLLEGE ADMIN ====================

  Future<List<DepartmentAnalytics>> getDepartmentAnalytics() async {
    final data = await _request('GET', '/api/reports/analytics') as List;
    return data
        .map((e) =>
            DepartmentAnalytics.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<DepartmentItem>> listDepartments() async {
    final data = await _request('GET', '/api/institution/departments') as List;
    return data
        .map((e) => DepartmentItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createDepartment({
    required String name,
    required String code,
  }) async {
    await _request(
      'POST',
      '/api/institution/departments',
      body: {'name': name.trim(), 'code': code.trim()},
    );
  }

  Future<List<ProgramItem>> listPrograms() async {
    final data = await _request('GET', '/api/institution/programs') as List;
    return data
        .map((e) => ProgramItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createProgram({
    required int departmentId,
    required String name,
    required String level,
    required int durationYears,
  }) async {
    await _request(
      'POST',
      '/api/institution/programs',
      body: {
        'department_id': departmentId,
        'name': name.trim(),
        'level': level,
        'duration_years': durationYears,
      },
    );
  }

  Future<List<BatchItem>> listBatches() async {
    final data = await _request('GET', '/api/institution/batches') as List;
    return data
        .map((e) => BatchItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createBatch({
    required int programId,
    required int startYear,
    required int endYear,
  }) async {
    await _request(
      'POST',
      '/api/institution/batches',
      body: {
        'program_id': programId,
        'start_year': startYear,
        'end_year': endYear,
      },
    );
  }

  Future<List<SectionItem>> listSections() async {
    final data = await _request('GET', '/api/institution/sections') as List;
    return data
        .map((e) => SectionItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createSection({
    required int batchId,
    required String name,
  }) async {
    await _request(
      'POST',
      '/api/institution/sections',
      body: {'batch_id': batchId, 'name': name.trim()},
    );
  }

  Future<List<LabGroupItem>> listLabGroups({int? sectionId}) async {
    final qs = sectionId != null ? '?section_id=$sectionId' : '';
    final data = await _request('GET', '/api/institution/lab-groups$qs') as List;
    return data
        .map((e) => LabGroupItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createLabGroup({
    required int sectionId,
    required String name,
  }) async {
    await _request(
      'POST',
      '/api/institution/lab-groups',
      body: {'section_id': sectionId, 'name': name.trim()},
    );
  }

  Future<List<AcademicTerm>> listAcademicTerms() async {
    final data = await _request('GET', '/api/institution/academic-terms') as List;
    return data
        .map((e) => AcademicTerm.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createAcademicTerm({
    required String academicYear,
    required String termType,
    required String startDate,
    required String endDate,
    bool isCurrent = false,
  }) async {
    await _request(
      'POST',
      '/api/institution/academic-terms',
      body: {
        'academic_year': academicYear.trim(),
        'term_type': termType,
        'start_date': startDate.trim(),
        'end_date': endDate.trim(),
        'is_current': isCurrent,
      },
    );
  }

  Future<void> setCurrentTerm(int termId) async {
    await _request(
      'PATCH',
      '/api/institution/academic-terms/$termId',
      body: {'is_current': true},
    );
  }

  Future<double> getAttendanceThreshold() async {
    final data = await _request('GET', '/api/institution/settings') as Map;
    return parseDouble(data['attendance_threshold'], 75.0);
  }

  Future<double> updateAttendanceThreshold(double threshold) async {
    final data = await _request(
      'PUT',
      '/api/institution/settings',
      body: {'attendance_threshold': threshold},
    ) as Map;
    return parseDouble(data['attendance_threshold'], threshold);
  }

  Future<List<SubjectItem>> listSubjects() async {
    final data = await _request('GET', '/api/academic/subjects') as List;
    return data
        .map((e) => SubjectItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> createSubject({
    required int departmentId,
    required String code,
    required String name,
    required String subjectType,
    required int semester,
    required bool isElective,
    required double maxItMarks,
    required double maxAssignmentMarks,
    double? maxFinalExamMarks,
  }) async {
    await _request(
      'POST',
      '/api/academic/subjects',
      body: {
        'department_id': departmentId,
        'code': code.trim(),
        'name': name.trim(),
        'subject_type': subjectType,
        'semester': semester,
        'is_elective': isElective,
        'max_it_marks': maxItMarks,
        'max_assignment_marks': maxAssignmentMarks,
        'max_final_exam_marks': ?maxFinalExamMarks,
      },
    );
  }

  Future<List<FacultyItem>> listFaculty() async {
    final data = await _request('GET', '/api/academic/faculty') as List;
    return data
        .map((e) => FacultyItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> updateAssessmentMaxima({
    required int subjectId,
    required double maxItMarks,
    required double maxAssignmentMarks,
    required double? maxFinalExamMarks,
  }) async {
    await _request('PATCH', '/api/academic/subjects/$subjectId', body: {
      'max_it_marks': maxItMarks,
      'max_assignment_marks': maxAssignmentMarks,
      'max_final_exam_marks': maxFinalExamMarks,
    });
  }

  Future<void> createSubjectAssignment({
    required int subjectId,
    required int facultyId,
    required int sectionId,
    int? labGroupId,
    required int termId,
  }) async {
    await _request(
      'POST',
      '/api/academic/assignments',
      body: {
        'subject_id': subjectId,
        'faculty_id': facultyId,
        'section_id': sectionId,
        'lab_group_id': ?labGroupId,
        'term_id': termId,
      },
    );
  }

  Future<void> createTimetableSlot({
    required int subjectAssignmentId,
    required int dayOfWeek,
    required int periodNo,
    required String startTime,
    required String endTime,
    required String room,
  }) async {
    await _request(
      'POST',
      '/api/timetable/slots',
      body: {
        'subject_assignment_id': subjectAssignmentId,
        'day_of_week': dayOfWeek,
        'period_no': periodNo,
        'start_time': startTime,
        'end_time': endTime,
        'room': room.trim(),
      },
    );
  }

  Future<void> deleteTimetableSlot(int slotId) async {
    await _request('DELETE', '/api/timetable/slots/$slotId');
  }

  Future<int> generateLectureSessions({
    required String startDate,
    required String endDate,
    int? termId,
    int? sectionId,
  }) async {
    final data = await _request(
      'POST',
      '/api/timetable/sessions/generate',
      body: {
        'start_date': startDate,
        'end_date': endDate,
        'term_id': ?termId,
        'section_id': ?sectionId,
      },
    ) as Map;
    return parseInt(data['count']);
  }

  Future<String> exportTimetableCsv({int? termId, int? sectionId}) async {
    final query = Uri(
      queryParameters: {
        if (termId != null) 'term_id': '$termId',
        if (sectionId != null) 'section_id': '$sectionId',
      },
    ).query;
    final suffix = query.isEmpty ? '' : '?$query';
    final text = await _request(
      'GET',
      '/api/timetable/slots/export-csv$suffix',
      expectText: true,
    );
    return text.toString();
  }
}
