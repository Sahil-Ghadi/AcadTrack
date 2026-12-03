String subjectShortName(String name, {String? fallbackCode}) {
  final cleaned = name
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(RegExp(r'[^A-Za-z0-9\s]'), ' ')
      .trim();
  if (cleaned.isEmpty) return fallbackCode ?? '';

  final rawWords = cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  var isLab = false;
  if (rawWords.length > 1 &&
      (rawWords.last.toLowerCase() == 'lab' ||
          rawWords.last.toLowerCase() == 'laboratory')) {
    isLab = true;
    rawWords.removeLast();
  }

  const stopWords = {'and', 'of', 'in', 'for', 'the', 'to', 'with', 'on', 'a', 'an'};
  final words = rawWords.where((w) => !stopWords.contains(w.toLowerCase())).toList();
  final source = words.isNotEmpty ? words : rawWords;

  String abbr;
  if (source.length == 1) {
    final w = source.first.toUpperCase();
    abbr = w.length <= 6 ? w : w.substring(0, 4);
  } else {
    abbr = source.map((w) => w[0].toUpperCase()).join();
  }
  return isLab ? '$abbr Lab' : abbr;
}

int parseInt(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}

int? parseNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

double parseDouble(dynamic v, [double fallback = 0.0]) {
  if (v == null) return fallback;
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

double? parseNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

bool parseBool(dynamic v, [bool fallback = false]) {
  if (v == null) return fallback;
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v.toString().toLowerCase();
  if (s == 'true' || s == '1') return true;
  if (s == 'false' || s == '0') return false;
  return fallback;
}

String shortTime(dynamic raw) {
  if (raw == null) return '';
  final s = raw.toString();
  return s.length >= 5 ? s.substring(0, 5) : s;
}

String shortDate(dynamic raw) {
  if (raw == null) return '';
  final s = raw.toString();
  return s.length >= 10 ? s.substring(0, 10) : s;
}

class AppUser {
  final int id;
  final String email;
  final String role;
  final int collegeId;
  final int? departmentId;

  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    required this.collegeId,
    this.departmentId,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: parseInt(json['id']),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'student').toString(),
      collegeId: parseInt(json['collegeId'] ?? json['college_id']),
      departmentId: parseNullableInt(json['departmentId'] ?? json['department_id']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'role': role,
        'collegeId': collegeId,
        'departmentId': departmentId,
      };

  String get displayRole {
    switch (role) {
      case 'college_admin':
        return 'College Admin';
      case 'dept_admin':
        return 'HOD / Dept Admin';
      case 'faculty':
        return 'Faculty';
      case 'student':
        return 'Student';
      default:
        return role;
    }
  }
}

class AcademicTerm {
  final int id;
  final String academicYear;
  final String termType;
  final String startDate;
  final String endDate;
  final bool isCurrent;

  const AcademicTerm({
    required this.id,
    required this.academicYear,
    required this.termType,
    required this.startDate,
    required this.endDate,
    required this.isCurrent,
  });

  factory AcademicTerm.fromJson(Map<String, dynamic> json) {
    return AcademicTerm(
      id: parseInt(json['id']),
      academicYear: (json['academic_year'] ?? '').toString(),
      termType: (json['term_type'] ?? 'odd').toString(),
      startDate: shortDate(json['start_date']),
      endDate: shortDate(json['end_date']),
      isCurrent: parseBool(json['is_current']),
    );
  }

  String get label =>
      'AY $academicYear • ${termType == 'even' ? 'Even' : 'Odd'} Sem';
}

class StudentProfile {
  final int id;
  final String rollNo;
  final String fullName;
  final int admissionYear;
  final int sectionId;
  final String sectionName;
  final String? labGroupName;
  final String programName;
  final String departmentName;

  const StudentProfile({
    required this.id,
    required this.rollNo,
    required this.fullName,
    required this.admissionYear,
    required this.sectionId,
    required this.sectionName,
    this.labGroupName,
    required this.programName,
    required this.departmentName,
  });

  factory StudentProfile.fromJson(Map<String, dynamic> json) {
    return StudentProfile(
      id: parseInt(json['id']),
      rollNo: (json['roll_no'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      admissionYear: parseInt(json['admission_year']),
      sectionId: parseInt(json['section_id']),
      sectionName: (json['section_name'] ?? '').toString(),
      labGroupName: json['lab_group_name']?.toString(),
      programName: (json['program_name'] ?? '').toString(),
      departmentName: (json['department_name'] ?? '').toString(),
    );
  }
}

class StudentSubjectReport {
  final int subjectAssignmentId;
  final int subjectId;
  final String subjectCode;
  final String subjectName;
  final String subjectType;
  final bool isElective;
  final double maxItMarks;
  final double maxAssignmentMarks;
  final double? maxFinalExamMarks;
  final double? _internalMaximum;
  double get maxInternalMarks => _internalMaximum ?? (subjectType == 'lab' ? 15 : maxItMarks + maxAssignmentMarks);
  final bool internalSchemePending;
  final String facultyName;
  final int totalLectures;
  final int presentCount;
  final int missingCount;
  final bool attendancePending;
  final double attendancePct;
  final double attendanceThreshold;
  final bool isEligible;
  final double? it1;
  final double? it2;
  final double? it3;
  final double? assignment;
  final double? bestOfTwoIt;
  final double? totalInternalMarks;

  const StudentSubjectReport({
    required this.subjectAssignmentId,
    required this.subjectId,
    required this.subjectCode,
    required this.subjectName,
    required this.subjectType,
    required this.isElective,
    required this.maxItMarks,
    required this.maxAssignmentMarks,
    double? maxInternalMarks,
    this.internalSchemePending = false,
    this.maxFinalExamMarks,
    required this.facultyName,
    required this.totalLectures,
    required this.presentCount,
    this.missingCount = 0,
    this.attendancePending = false,
    required this.attendancePct,
    required this.attendanceThreshold,
    required this.isEligible,
    this.it1,
    this.it2,
    this.it3,
    this.assignment,
    this.bestOfTwoIt,
    this.totalInternalMarks,
  }) : _internalMaximum = maxInternalMarks;

  String get shortName => subjectShortName(subjectName, fallbackCode: subjectCode);

  factory StudentSubjectReport.fromJson(Map<String, dynamic> json) {
    final total = parseInt(json['total_lectures']);
    final present = parseInt(json['present_count']);
    final threshold = parseDouble(json['attendance_threshold'], 75.0);
    final pct = parseNullableDouble(json['attendance_pct']);
    final missing = parseInt(json['missing_count']);
    final pending = pct == null || total == 0 || missing > 0;

    return StudentSubjectReport(
      subjectAssignmentId: parseInt(json['subject_assignment_id']),
      subjectId: parseInt(json['subject_id']),
      subjectCode: (json['subject_code'] ?? '').toString(),
      subjectName: (json['subject_name'] ?? '').toString(),
      subjectType: (json['subject_type'] ?? 'theory').toString(),
      isElective: parseBool(json['is_elective']),
      maxItMarks: parseDouble(json['max_it_marks'], 20),
      maxInternalMarks: parseNullableDouble(json['max_internal_marks']),
      internalSchemePending: parseBool(json['internal_scheme_pending']),
      maxAssignmentMarks: parseDouble(json['max_assignment_marks'], 10),
      maxFinalExamMarks: parseNullableDouble(json['max_final_exam_marks']),
      facultyName: (json['faculty_name'] ?? '').toString(),
      totalLectures: total,
      presentCount: present,
      attendancePct: pct ?? 0,
      attendancePending: pending,
      missingCount: missing,
      attendanceThreshold: threshold,
      isEligible: !pending && (json['is_eligible'] != null
          ? parseBool(json['is_eligible']) : pct >= threshold),
      it1: parseNullableDouble(json['it1']),
      it2: parseNullableDouble(json['it2']),
      it3: parseNullableDouble(json['it3']),
      assignment: parseNullableDouble(json['assignment']),
      bestOfTwoIt: parseNullableDouble(json['best_of_two_it']),
      totalInternalMarks: parseNullableDouble(json['total_internal_marks']),
    );
  }

  int get missedLectures => (totalLectures - presentCount - missingCount).clamp(0, 9999);
}

class StudentReport {
  final StudentProfile student;
  final List<StudentSubjectReport> subjects;

  const StudentReport({required this.student, required this.subjects});

  factory StudentReport.fromJson(Map<String, dynamic> json) {
    return StudentReport(
      student: StudentProfile.fromJson(
        Map<String, dynamic>.from(json['student'] as Map),
      ),
      subjects: (json['subjects'] as List? ?? [])
          .map((e) => StudentSubjectReport.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  int get totalLectures =>
      subjects.fold(0, (sum, s) => sum + s.totalLectures);
  int get totalPresent =>
      subjects.fold(0, (sum, s) => sum + s.presentCount);
  int get totalMissed => subjects.fold(0, (sum, s) => sum + s.missedLectures);

  bool get attendancePending => !subjects.any((s) => !s.attendancePending);
  int get pendingSubjectsCount => subjects.where((s) => s.attendancePending).length;

  double get overallAttendancePct {
    final assessed = subjects.where((s) => !s.attendancePending);
    final held = assessed.fold(0, (sum, s) => sum + s.totalLectures);
    final present = assessed.fold(0, (sum, s) => sum + s.presentCount);
    return held == 0 ? 0 : present * 100.0 / held;
  }

  double? get internalMarksPct {
    var earned = 0.0;
    var possible = 0.0;
    for (final subject in subjects) {
      final score = subject.totalInternalMarks;
      if (score == null) continue;
      earned += score;
      possible += subject.maxInternalMarks;
    }
    return possible > 0 ? earned * 100 / possible : null;
  }

  double get threshold =>
      subjects.isNotEmpty ? subjects.first.attendanceThreshold : 75.0;

  int get eligibleSubjectsCount =>
      subjects.where((s) => s.isEligible).length;

  int get shortageSubjectsCount =>
      subjects.where((s) => !s.attendancePending && !s.isEligible).length;
}

class TimetableSlot {
  final int id;
  final int subjectAssignmentId;
  final int facultyId;
  final int termId;
  final int dayOfWeek;
  final int periodNo;
  final String startTime;
  final String endTime;
  final String room;
  final String subjectCode;
  final String subjectName;
  final String subjectType;
  final int sectionId;
  final String sectionName;
  final String? labGroupName;
  final String facultyName;
  final String departmentName;
  final String programName;
  final String programLevel;
  final String academicYear;
  final int batchStartYear;
  final int batchEndYear;

  const TimetableSlot({
    required this.id,
    required this.subjectAssignmentId,
    required this.facultyId,
    required this.termId,
    required this.dayOfWeek,
    required this.periodNo,
    required this.startTime,
    required this.endTime,
    required this.room,
    required this.subjectCode,
    required this.subjectName,
    required this.subjectType,
    required this.sectionId,
    required this.sectionName,
    this.labGroupName,
    required this.facultyName,
    required this.departmentName,
    this.programName = '',
    this.programLevel = '',
    this.academicYear = '',
    this.batchStartYear = 0,
    this.batchEndYear = 0,
  });

  String get shortName => subjectShortName(subjectName, fallbackCode: subjectCode);

  factory TimetableSlot.fromJson(Map<String, dynamic> json) {
    return TimetableSlot(
      id: parseInt(json['id']),
      subjectAssignmentId: parseInt(json['subject_assignment_id']),
      facultyId: parseInt(json['faculty_id']),
      termId: parseInt(json['term_id']),
      dayOfWeek: parseInt(json['day_of_week'], 1),
      periodNo: parseInt(json['period_no'], 1),
      startTime: shortTime(json['start_time']),
      endTime: shortTime(json['end_time']),
      room: (json['room'] ?? '').toString(),
      subjectCode: (json['subject_code'] ?? '').toString(),
      subjectName: (json['subject_name'] ?? '').toString(),
      subjectType: (json['subject_type'] ?? 'theory').toString(),
      sectionId: parseInt(json['section_id']),
      sectionName: (json['section_name'] ?? '').toString(),
      labGroupName: json['lab_group_name']?.toString(),
      facultyName: (json['faculty_name'] ?? '').toString(),
      departmentName: (json['department_name'] ?? '').toString(),
      programName: (json['program_name'] ?? '').toString(),
      programLevel: (json['program_level'] ?? '').toString(),
      academicYear: (json['academic_year'] ?? '').toString(),
      batchStartYear: parseInt(json['start_year']),
      batchEndYear: parseInt(json['end_year']),
    );
  }

  String get cohortYearLabel {
    if (batchStartYear == 0) return '';
    final termYear = RegExp(r'^\d{4}').stringMatch(academicYear);
    final year = (int.tryParse(termYear ?? '') ?? 0) - batchStartYear + 1;
    if (year < 1 || year > batchEndYear - batchStartYear) {
      return '$batchStartYear–$batchEndYear cohort';
    }
    const undergraduateYears = ['FE', 'SE', 'TE', 'BE'];
    if (programLevel == 'B.E.' && year <= undergraduateYears.length) {
      return undergraduateYears[year - 1];
    }
    if (programLevel == 'M.E.') return 'ME-$year';
    return 'Year $year';
  }

  String get dayName {
    const days = ['', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    if (dayOfWeek >= 1 && dayOfWeek <= 7) return days[dayOfWeek];
    return 'Day $dayOfWeek';
  }
}

class FacultyLecture {
  final int id;
  final int timetableSlotId;
  final String sessionDate;
  final String status;
  final bool isLocked;
  final int periodNo;
  final String startTime;
  final String endTime;
  final String room;
  final int subjectAssignmentId;
  final int subjectId;
  final String subjectCode;
  final String subjectName;
  final String subjectType;
  final bool isElective;
  final int sectionId;
  final String sectionName;
  final String? labGroupName;
  final int attendanceCount;
  final int presentCount;

  const FacultyLecture({
    required this.id,
    required this.timetableSlotId,
    required this.sessionDate,
    required this.status,
    required this.isLocked,
    required this.periodNo,
    required this.startTime,
    required this.endTime,
    required this.room,
    required this.subjectAssignmentId,
    required this.subjectId,
    required this.subjectCode,
    required this.subjectName,
    required this.subjectType,
    required this.isElective,
    required this.sectionId,
    required this.sectionName,
    this.labGroupName,
    required this.attendanceCount,
    required this.presentCount,
  });

  String get shortName => subjectShortName(subjectName, fallbackCode: subjectCode);

  factory FacultyLecture.fromJson(Map<String, dynamic> json) {
    return FacultyLecture(
      id: parseInt(json['id']),
      timetableSlotId: parseInt(json['timetable_slot_id']),
      sessionDate: shortDate(json['session_date']),
      status: (json['status'] ?? 'scheduled').toString(),
      isLocked: parseBool(json['is_locked']),
      periodNo: parseInt(json['period_no'], 1),
      startTime: shortTime(json['start_time']),
      endTime: shortTime(json['end_time']),
      room: (json['room'] ?? '').toString(),
      subjectAssignmentId: parseInt(json['subject_assignment_id']),
      subjectId: parseInt(json['subject_id']),
      subjectCode: (json['subject_code'] ?? '').toString(),
      subjectName: (json['subject_name'] ?? '').toString(),
      subjectType: (json['subject_type'] ?? 'theory').toString(),
      isElective: parseBool(json['is_elective']),
      sectionId: parseInt(json['section_id']),
      sectionName: (json['section_name'] ?? '').toString(),
      labGroupName: json['lab_group_name']?.toString(),
      attendanceCount: parseInt(json['attendance_count']),
      presentCount: parseInt(json['present_count']),
    );
  }
}

class SessionStudent {
  final int id;
  final String rollNo;
  final String fullName;
  final String? labGroupName;
  final String? attendanceStatus;

  const SessionStudent({
    required this.id,
    required this.rollNo,
    required this.fullName,
    this.labGroupName,
    this.attendanceStatus,
  });

  factory SessionStudent.fromJson(Map<String, dynamic> json) {
    return SessionStudent(
      id: parseInt(json['id']),
      rollNo: (json['roll_no'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      labGroupName: json['lab_group_name']?.toString(),
      attendanceStatus: json['attendance_status']?.toString(),
    );
  }
}

class SubjectAssignmentItem {
  final int id;
  final int subjectId;
  final int facultyId;
  final int sectionId;
  final int? labGroupId;
  final int termId;
  final String subjectCode;
  final String subjectName;
  final String subjectType;
  final bool isElective;
  final double maxItMarks;
  final double maxAssignmentMarks;
  final double? maxFinalExamMarks;
  final double? _internalMaximum;
  double get maxInternalMarks => _internalMaximum ?? (subjectType == 'lab' ? 15 : maxItMarks + maxAssignmentMarks);
  final bool internalSchemePending;
  final String facultyName;
  final String sectionName;
  final String? labGroupName;
  final String academicYear;
  final String termType;
  final String departmentName;

  const SubjectAssignmentItem({
    required this.id,
    required this.subjectId,
    required this.facultyId,
    required this.sectionId,
    this.labGroupId,
    required this.termId,
    required this.subjectCode,
    required this.subjectName,
    required this.subjectType,
    required this.isElective,
    required this.maxItMarks,
    required this.maxAssignmentMarks,
    double? maxInternalMarks,
    this.internalSchemePending = false,
    this.maxFinalExamMarks,
    required this.facultyName,
    required this.sectionName,
    this.labGroupName,
    required this.academicYear,
    required this.termType,
    required this.departmentName,
  }) : _internalMaximum = maxInternalMarks;

  factory SubjectAssignmentItem.fromJson(Map<String, dynamic> json) {
    return SubjectAssignmentItem(
      id: parseInt(json['id']),
      subjectId: parseInt(json['subject_id']),
      facultyId: parseInt(json['faculty_id']),
      sectionId: parseInt(json['section_id']),
      labGroupId: parseNullableInt(json['lab_group_id']),
      termId: parseInt(json['term_id']),
      subjectCode: (json['subject_code'] ?? '').toString(),
      subjectName: (json['subject_name'] ?? '').toString(),
      subjectType: (json['subject_type'] ?? 'theory').toString(),
      isElective: parseBool(json['is_elective']),
      maxItMarks: parseDouble(json['max_it_marks'], 20),
      maxInternalMarks: parseNullableDouble(json['max_internal_marks']),
      internalSchemePending: parseBool(json['internal_scheme_pending']),
      maxAssignmentMarks: parseDouble(json['max_assignment_marks'], 10),
      maxFinalExamMarks: parseNullableDouble(json['max_final_exam_marks']),
      facultyName: (json['faculty_name'] ?? '').toString(),
      sectionName: (json['section_name'] ?? '').toString(),
      labGroupName: json['lab_group_name']?.toString(),
      academicYear: (json['academic_year'] ?? '').toString(),
      termType: (json['term_type'] ?? '').toString(),
      departmentName: (json['department_name'] ?? '').toString(),
    );
  }

  String get shortName => subjectShortName(subjectName, fallbackCode: subjectCode);

  String get shortTag =>
      '$shortName • Sec $sectionName${labGroupName != null ? ' ($labGroupName)' : ''}';
}

class AssignmentMarksStudent {
  final int studentId;
  final String rollNo;
  final String fullName;
  final double? it1;
  final double? it2;
  final double? it3;
  final double? assignment;
  final double? bestOfTwoIt;
  final double? totalInternalMarks;

  const AssignmentMarksStudent({
    required this.studentId,
    required this.rollNo,
    required this.fullName,
    this.it1,
    this.it2,
    this.it3,
    this.assignment,
    this.bestOfTwoIt,
    this.totalInternalMarks,
  });

  factory AssignmentMarksStudent.fromJson(Map<String, dynamic> json) {
    return AssignmentMarksStudent(
      studentId: parseInt(json['student_id']),
      rollNo: (json['roll_no'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      it1: parseNullableDouble(json['it1']),
      it2: parseNullableDouble(json['it2']),
      it3: parseNullableDouble(json['it3']),
      assignment: parseNullableDouble(json['assignment']),
      bestOfTwoIt: parseNullableDouble(json['best_of_two_it']),
      totalInternalMarks: parseNullableDouble(json['total_internal_marks']),
    );
  }
}

class ClassStats {
  final int totalStudents;
  final int eligibleCount;
  final int belowThresholdCount;
  final int pendingCount;
  final double averageAttendancePct;
  final int under50;
  final int fiftyTo75;
  final int seventyFiveTo85;
  final int above85;
  final double? it1Avg;
  final double? it2Avg;
  final double? it3Avg;
  final double? assignmentAvg;
  final double? bestOfTwoAvg;
  final double? internalAvg;
  final double maxItMarks;
  final double maxAssignmentMarks;
  final double? _internalMaximum;
  double get maxInternalMarks => _internalMaximum ?? maxItMarks + maxAssignmentMarks;
  final bool internalSchemePending;

  const ClassStats({
    required this.totalStudents,
    required this.eligibleCount,
    required this.belowThresholdCount,
    this.pendingCount = 0,
    required this.averageAttendancePct,
    required this.under50,
    required this.fiftyTo75,
    required this.seventyFiveTo85,
    required this.above85,
    this.it1Avg,
    this.it2Avg,
    this.it3Avg,
    this.assignmentAvg,
    this.bestOfTwoAvg,
    this.internalAvg,
    required this.maxItMarks,
    required this.maxAssignmentMarks,
    double? maxInternalMarks,
    this.internalSchemePending = false,
  }) : _internalMaximum = maxInternalMarks;

  factory ClassStats.fromJson(Map<String, dynamic> json) {
    final dist = Map<String, dynamic>.from(json['distribution'] as Map? ?? {});
    final marks = Map<String, dynamic>.from(json['marksAverages'] as Map? ?? {});
    final assign = Map<String, dynamic>.from(json['assignment'] as Map? ?? {});
    return ClassStats(
      totalStudents: parseInt(json['totalStudents']),
      eligibleCount: parseInt(json['eligibleCount']),
      belowThresholdCount: parseInt(json['belowThresholdCount']),
      pendingCount: parseInt(json['pendingCount']),
      averageAttendancePct: parseDouble(json['averageAttendancePct']),
      under50: parseInt(dist['under50']),
      fiftyTo75: parseInt(dist['fiftyTo75']),
      seventyFiveTo85: parseInt(dist['seventyFiveTo85']),
      above85: parseInt(dist['above85']),
      it1Avg: parseNullableDouble(marks['it1']),
      it2Avg: parseNullableDouble(marks['it2']),
      it3Avg: parseNullableDouble(marks['it3']),
      assignmentAvg: parseNullableDouble(marks['assignment']),
      bestOfTwoAvg: parseNullableDouble(marks['best_of_two_it']),
      internalAvg: parseNullableDouble(marks['total_internal_marks']),
      maxItMarks: parseDouble(assign['max_it_marks'], 20),
      maxInternalMarks: parseNullableDouble(assign['max_internal_marks']),
      internalSchemePending: parseBool(assign['internal_scheme_pending']),
      maxAssignmentMarks: parseDouble(assign['max_assignment_marks'], 10),
    );
  }
}

class DepartmentAnalytics {
  final int departmentId;
  final String departmentName;
  final String departmentCode;
  final int totalStudents;
  final int totalFaculty;
  final int totalSubjectAssignments;
  final double avgAttendancePct;
  final bool attendancePending;
  final int pendingStudents;
  final int belowThresholdCount;
  final int eligibleCount;
  final int assessedStudents;
  final double? avgMarks;

  const DepartmentAnalytics({
    required this.departmentId,
    required this.departmentName,
    required this.departmentCode,
    required this.totalStudents,
    required this.totalFaculty,
    required this.totalSubjectAssignments,
    required this.avgAttendancePct,
    this.attendancePending = false,
    this.pendingStudents = 0,
    required this.belowThresholdCount,
    required this.eligibleCount,
    required this.assessedStudents,
    this.avgMarks,
  });

  factory DepartmentAnalytics.fromJson(Map<String, dynamic> json) {
    return DepartmentAnalytics(
      departmentId: parseInt(json['department_id']),
      departmentName: (json['department_name'] ?? '').toString(),
      departmentCode: (json['department_code'] ?? '').toString(),
      totalStudents: parseInt(json['total_students']),
      totalFaculty: parseInt(json['total_faculty']),
      totalSubjectAssignments: parseInt(json['total_subject_assignments']),
      attendancePending: (json['avg_attendance_pct'] ?? json['average_attendance_pct']) == null,
      pendingStudents: parseInt(json['pending_students']),
      avgAttendancePct: parseDouble(
          json['avg_attendance_pct'] ?? json['average_attendance_pct']),
      belowThresholdCount: parseInt(
          json['below_threshold_count'] ?? json['below_threshold_students']),
      eligibleCount:
          parseInt(json['eligible_count'] ?? json['eligible_students']),
      assessedStudents: parseInt(json['assessed_students']),
      avgMarks: parseNullableDouble(json['avg_marks']),
    );
  }
}

class DepartmentItem {
  final int id;
  final String name;
  final String code;
  final bool isActive;

  const DepartmentItem({
    required this.id,
    required this.name,
    required this.code,
    required this.isActive,
  });

  factory DepartmentItem.fromJson(Map<String, dynamic> json) {
    return DepartmentItem(
      id: parseInt(json['id']),
      name: (json['name'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      isActive: parseBool(json['is_active'], true),
    );
  }
}

class ProgramItem {
  final int id;
  final int departmentId;
  final String name;
  final String level;
  final int durationYears;
  final String departmentName;

  const ProgramItem({
    required this.id,
    required this.departmentId,
    required this.name,
    required this.level,
    required this.durationYears,
    required this.departmentName,
  });

  factory ProgramItem.fromJson(Map<String, dynamic> json) {
    return ProgramItem(
      id: parseInt(json['id']),
      departmentId: parseInt(json['department_id']),
      name: (json['name'] ?? '').toString(),
      level: (json['level'] ?? 'B.E.').toString(),
      durationYears: parseInt(json['duration_years'], 4),
      departmentName: (json['department_name'] ?? '').toString(),
    );
  }
}

class BatchItem {
  final int id;
  final int programId;
  final int startYear;
  final int endYear;
  final String programName;
  final String programLevel;
  final String departmentCode;

  const BatchItem({
    required this.id,
    required this.programId,
    required this.startYear,
    required this.endYear,
    required this.programName,
    required this.programLevel,
    required this.departmentCode,
  });

  factory BatchItem.fromJson(Map<String, dynamic> json) {
    return BatchItem(
      id: parseInt(json['id']),
      programId: parseInt(json['program_id']),
      startYear: parseInt(json['start_year']),
      endYear: parseInt(json['end_year']),
      programName: (json['program_name'] ?? '').toString(),
      programLevel: (json['program_level'] ?? '').toString(),
      departmentCode: (json['department_code'] ?? '').toString(),
    );
  }
}

class SectionItem {
  final int id;
  final int batchId;
  final String name;
  final int startYear;
  final int endYear;
  final String programName;
  final String departmentCode;

  const SectionItem({
    required this.id,
    required this.batchId,
    required this.name,
    required this.startYear,
    required this.endYear,
    required this.programName,
    required this.departmentCode,
  });

  factory SectionItem.fromJson(Map<String, dynamic> json) {
    return SectionItem(
      id: parseInt(json['id']),
      batchId: parseInt(json['batch_id']),
      name: (json['name'] ?? '').toString(),
      startYear: parseInt(json['start_year']),
      endYear: parseInt(json['end_year']),
      programName: (json['program_name'] ?? '').toString(),
      departmentCode: (json['department_code'] ?? '').toString(),
    );
  }
}

class LabGroupItem {
  final int id;
  final int sectionId;
  final String name;
  final String sectionName;

  const LabGroupItem({
    required this.id,
    required this.sectionId,
    required this.name,
    required this.sectionName,
  });

  factory LabGroupItem.fromJson(Map<String, dynamic> json) {
    return LabGroupItem(
      id: parseInt(json['id']),
      sectionId: parseInt(json['section_id']),
      name: (json['name'] ?? '').toString(),
      sectionName: (json['section_name'] ?? '').toString(),
    );
  }
}

class FacultyItem {
  final int id;
  final int userId;
  final String employeeCode;
  final String fullName;
  final String? designation;
  final String email;
  final int departmentId;
  final String departmentName;

  const FacultyItem({
    required this.id,
    required this.userId,
    required this.employeeCode,
    required this.fullName,
    this.designation,
    required this.email,
    required this.departmentId,
    required this.departmentName,
  });

  factory FacultyItem.fromJson(Map<String, dynamic> json) {
    return FacultyItem(
      id: parseInt(json['id']),
      userId: parseInt(json['user_id']),
      employeeCode: (json['employee_code'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      designation: json['designation']?.toString(),
      email: (json['email'] ?? '').toString(),
      departmentId: parseInt(json['department_id']),
      departmentName: (json['department_name'] ?? '').toString(),
    );
  }
}

class SubjectItem {
  final int id;
  final int departmentId;
  final String code;
  final String name;
  final String subjectType;
  final int semester;
  final bool isElective;
  final double maxItMarks;
  final double maxAssignmentMarks;
  final double? maxFinalExamMarks;

  const SubjectItem({
    required this.id,
    required this.departmentId,
    required this.code,
    required this.name,
    required this.subjectType,
    required this.semester,
    required this.isElective,
    required this.maxItMarks,
    required this.maxAssignmentMarks,
    this.maxFinalExamMarks,
  });

  factory SubjectItem.fromJson(Map<String, dynamic> json) {
    return SubjectItem(
      id: parseInt(json['id']),
      departmentId: parseInt(json['department_id']),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      subjectType: (json['subject_type'] ?? 'theory').toString(),
      semester: parseInt(json['semester'], 5),
      isElective: parseBool(json['is_elective']),
      maxItMarks: parseDouble(json['max_it_marks'], 20),
      maxAssignmentMarks: parseDouble(json['max_assignment_marks'], 10),
      maxFinalExamMarks: parseNullableDouble(json['max_final_exam_marks']),
    );
  }
}

