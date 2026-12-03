import 'acadtrack_models.dart';

class AttendanceStreaks {
  final int current;
  final int longest;
  final int daily;
  final int finalizedSessions;
  final int? nextMilestone;
  final List<StreakAchievement> achievements;
  final List<AttendanceDay> week;
  final List<SubjectStreak> subjects;

  AttendanceStreaks.fromJson(Map<String, dynamic> json)
    : current = parseInt(json['current_lecture_streak']),
      longest = parseInt(json['longest_lecture_streak']),
      daily = parseInt(json['current_daily_streak']),
      finalizedSessions = parseInt(json['finalized_sessions']),
      nextMilestone = json['next_milestone'] as int?,
      achievements = (json['achievements'] as List)
          .cast<Map<String, dynamic>>()
          .map(StreakAchievement.fromJson)
          .toList(),
      week = (json['week'] as List)
          .cast<Map<String, dynamic>>()
          .map(AttendanceDay.fromJson)
          .toList(),
      subjects = (json['subjects'] as List)
          .cast<Map<String, dynamic>>()
          .map(SubjectStreak.fromJson)
          .toList();
}

class StreakAchievement {
  final int sessions;
  final bool earned;

  StreakAchievement.fromJson(Map<String, dynamic> json)
    : sessions = parseInt(json['sessions']),
      earned = parseBool(json['earned']);
}

class AttendanceDay {
  final DateTime date;
  final bool upcoming;
  final int present;
  final int absent;
  final int pending;

  AttendanceDay.fromJson(Map<String, dynamic> json)
    : date = DateTime.parse(json['date'] as String),
      upcoming = parseBool(json['upcoming']),
      present = parseInt(json['present']),
      absent = parseInt(json['absent']),
      pending = parseInt(json['pending']);
}

class SubjectStreak {
  final String code;
  final String name;
  final int current;
  final int longest;

  SubjectStreak.fromJson(Map<String, dynamic> json)
    : code = json['subject_code'] as String,
      name = json['subject_name'] as String,
      current = parseInt(json['current_streak']),
      longest = parseInt(json['longest_streak']);
}
