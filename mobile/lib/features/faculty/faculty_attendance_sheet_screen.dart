import '../../core/widgets/csv_workflow.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

/// Middle-screen reference layout for marking & permanently locking lecture attendance.
class FacultyAttendanceSheetScreen extends StatefulWidget {
  final ApiClient api;
  final FacultyLecture lecture;

  const FacultyAttendanceSheetScreen({
    super.key,
    required this.api,
    required this.lecture,
  });

  @override
  State<FacultyAttendanceSheetScreen> createState() =>
      _FacultyAttendanceSheetScreenState();
}

class _FacultyAttendanceSheetScreenState
    extends State<FacultyAttendanceSheetScreen> {
  late FacultyLecture _session;
  List<SessionStudent> _students = [];
  final Map<int, String> _statusMap = {}; // studentId -> 'present' | 'absent'
  int _filterTab = 0; // 0: All, 1: Absent, 2: Present
  bool _loading = true;
  bool _submitting = false;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _session = widget.lecture;
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.api.getSessionStudents(_session.id);
      if (!mounted) return;
      _statusMap.clear();
      for (final s in res.students) {
        _statusMap[s.id] = s.attendanceStatus ?? 'present';
      }
      setState(() {
        _session = res.session;
        _students = res.students;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _presentCount =>
      _statusMap.values.where((v) => v == 'present').length;
  int get _absentCount =>
      _statusMap.values.where((v) => v == 'absent').length;

  void _markAll(String status) {
    if (_session.isLocked || _session.status == 'cancelled') return;
    setState(() {
      for (final s in _students) {
        _statusMap[s.id] = status;
      }
    });
  }

  Future<void> _submit({required bool lock}) async {
    if (_students.isEmpty) return;

    if (lock) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AcadColors.card(context),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Lock Attendance Permanently?',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Locking ${_session.subjectCode} (${_session.sessionDate}) marks it as Held. Database trigger trg_attendance_guard prevents any future edits.\n\nPresent: $_presentCount • Absent: $_absentCount',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AcadColors.obsidian,
                foregroundColor: AcadColors.lime,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lock Lecture'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _submitting = true);
    try {
      final records = _students
          .map((s) => {
                'student_id': s.id,
                'status': _statusMap[s.id] ?? 'present',
              })
          .toList();
      final msg = await widget.api.submitAttendance(
        _session.id,
        records: records,
        lock: lock,
      );
      _changed = true;
      await _loadStudents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AcadColors.dangerText,
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _cancelLecture() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AcadColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Cancel Lecture Session?',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'Cancelled lectures are automatically excluded from student attendance percentage calculations.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AcadColors.dotRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Lecture'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.cancelLectureSession(_session.id);
      _changed = true;
      await _loadStudents();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _session.isLocked;
    final cancelled = _session.status == 'cancelled';
    final readOnly = locked || cancelled || _loading || _submitting;
    final total = _students.length;
    final pct = total == 0 ? 0.0 : (_presentCount * 100.0 / total);

    final visibleStudents = _students.where((s) {
      final st = _statusMap[s.id] ?? 'present';
      if (_filterTab == 1) return st == 'absent';
      if (_filterTab == 2) return st == 'present';
      return true;
    }).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        backgroundColor: AcadColors.bg(context),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    CircleIconBtn(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.pop(context, _changed),
                    ),
                    if (!_loading && !_submitting && _error == null)
                      CsvAction(api: widget.api, entity: 'attendance', label: 'Attendance CSV',
                        scope: {'session_id': '${_session.id}'}, readOnly: readOnly,
                        description: '${_session.subjectCode} • Section ${_session.sectionName} • ${_session.sessionDate}',
                        refresh: () async { _changed = true; await _loadStudents(); }),
                    const Spacer(),
                    if (!readOnly) ...[
                      CircleIconBtn(
                        icon: Icons.save_outlined,
                        onTap: () => _submit(lock: false),
                      ),
                      const SizedBox(width: 8),
                      CircleIconBtn(
                        icon: Icons.cancel_outlined,
                        iconColor: AcadColors.dangerText,
                        onTap: _cancelLecture,
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: _loading && _students.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(),
                      )
                    : _error != null
                        ? Center(child: Text(_error!))
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                            children: [
                              Text(
                                _session.subjectName,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  height: 1.12,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_session.subjectCode} • Section ${_session.sectionName}${_session.labGroupName != null ? ' (${_session.labGroupName})' : ''}',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  color: AcadColors.textMuted(context),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$_presentCount',
                                    style:
                                        AcadTheme.displayNum(context, size: 50),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: 7, left: 4),
                                    child: Text(
                                      '/ $total PRESENT',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AcadColors.textMuted(context),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  PillBadge(
                                    text: cancelled
                                        ? 'Cancelled'
                                        : (locked
                                            ? 'Locked & Held'
                                            : 'Open Session'),
                                    bgColor: cancelled
                                        ? AcadColors.dangerBg
                                        : (locked
                                            ? AcadColors.cardMuted(context)
                                            : AcadColors.lime),
                                    textColor: cancelled
                                        ? AcadColors.dangerText
                                        : locked ? AcadColors.textPrimary(context) : AcadColors.obsidian,
                                    icon: locked
                                        ? Icons.lock_rounded
                                        : Icons.north_east_rounded,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _Chip(
                                      icon: Icons.schedule_rounded,
                                      label:
                                          'P${_session.periodNo} • ${_session.startTime}–${_session.endTime}'),
                                  _Chip(
                                      icon: Icons.meeting_room_outlined,
                                      label: 'Room ${_session.room}'),
                                  _Chip(
                                      icon: Icons.calendar_today_rounded,
                                      label: _session.sessionDate),
                                ],
                              ),
                              const SizedBox(height: 14),
                              // 4-Column Colored-Dot Summary
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 15),
                                decoration: BoxDecoration(
                                  color: AcadColors.card(context),
                                  borderRadius: BorderRadius.circular(24),
                                  border:
                                      Border.all(color: AcadColors.border(context)),
                                ),
                                child: Row(
                                  children: [
                                    _StatDot('Total', '$total',
                                        AcadColors.dotBlue),
                                    _StatDot('Present', '$_presentCount',
                                        AcadColors.dotLime),
                                    _StatDot('Absent', '$_absentCount',
                                        AcadColors.dotRed),
                                    _StatDot('Rate',
                                        '${pct.toStringAsFixed(0)}%',
                                        AcadColors.dotTeal),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              if (!readOnly)
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AcadColors.textPrimary(context),
                                          side: BorderSide(
                                              color: AcadColors.border(context)),
                                          backgroundColor: AcadColors.card(context),
                                          shape: const StadiumBorder(),
                                        ),
                                        onPressed: () => _markAll('present'),
                                        child: const Text('Mark All Present',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12.5)),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              Theme.of(context).colorScheme.error,
                                          side: BorderSide(
                                              color: AcadColors.border(context)),
                                          backgroundColor: AcadColors.card(context),
                                          shape: const StadiumBorder(),
                                        ),
                                        onPressed: () => _markAll('absent'),
                                        child: const Text('Mark All Absent',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12.5)),
                                      ),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 12),

                              // Underline Filter Tabs
                              Row(
                                children: [
                                  _FilterTab('All ($total)', _filterTab == 0,
                                      () => setState(() => _filterTab = 0)),
                                  const SizedBox(width: 20),
                                  _FilterTab(
                                      'Absent ($_absentCount)',
                                      _filterTab == 1,
                                      () => setState(() => _filterTab = 1)),
                                  const SizedBox(width: 20),
                                  _FilterTab(
                                      'Present ($_presentCount)',
                                      _filterTab == 2,
                                      () => setState(() => _filterTab = 2)),
                                ],
                              ),
                              Divider(
                                  height: 1, color: AcadColors.border(context)),
                              const SizedBox(height: 8),

                              ...visibleStudents.map((st) {
                                final isPresent =
                                    (_statusMap[st.id] ?? 'present') ==
                                        'present';
                                return Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                          color: AcadColors.border(context)),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isPresent
                                              ? AcadColors.dotLime
                                              : AcadColors.dotRed,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              st.fullName,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              '${st.rollNo}${st.labGroupName != null ? ' • Lab ${st.labGroupName}' : ''}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AcadColors.textMuted(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: readOnly
                                            ? null
                                            : () {
                                                setState(() {
                                                  _statusMap[st.id] = isPresent
                                                      ? 'absent'
                                                      : 'present';
                                                });
                                              },
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 160),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: isPresent
                                                ? AcadColors.lime
                                                : AcadColors.dangerBg,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            isPresent ? 'Present' : 'Absent',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: isPresent
                                                  ? AcadColors.obsidian
                                                  : AcadColors.dangerText,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
              ),
              StickyBottomActionBar(
                leadingIcon: readOnly
                    ? Icons.lock_rounded
                    : Icons.done_all_rounded,
                onLeadingTap: readOnly ? null : () => _markAll('present'),
                ctaLabel: cancelled
                    ? 'Lecture Cancelled'
                    : (locked ? 'Attendance Locked' : 'Submit & Lock Lecture'),
                trailingStat: '$_presentCount/$total P',
                loading: _submitting,
                disabled: readOnly,
                onCtaTap: () => _submit(lock: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Chip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AcadColors.card(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AcadColors.border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AcadColors.textPrimary(context)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _StatDot extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatDot(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text(
                value,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(label,
              style:
                  TextStyle(fontSize: 11.5, color: AcadColors.textMuted(context))),
        ],
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _FilterTab(this.label, this.active, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AcadColors.textPrimary(context) : AcadColors.textMuted(context),
              ),
            ),
          ),
          Container(
            height: 2.5,
            width: 46,
            color: active ? Theme.of(context).colorScheme.primary : Colors.transparent,
          ),
        ],
      ),
    );
  }
}
