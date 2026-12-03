import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

/// Matches the Middle Screen of the reference image ("Kiwi Matcha Glow Smoothie"):
/// Back/action bar, bold title, giant KPI + lime pill badge, metadata chips,
/// 4-column colored-dot metric card, underline tabs, and sticky bottom dark CTA!
class StudentSubjectDetailScreen extends StatefulWidget {
  final StudentSubjectReport subject;
  final List<TimetableSlot> slots;

  const StudentSubjectDetailScreen({
    super.key,
    required this.subject,
    required this.slots,
  });

  @override
  State<StudentSubjectDetailScreen> createState() =>
      _StudentSubjectDetailScreenState();
}

class _StudentSubjectDetailScreenState
    extends State<StudentSubjectDetailScreen> {
  int _detailTab = 0; // 0: Marks, 1: Schedule, 2: Clearance
  int _extraAttend = 0;
  int _extraMiss = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    final subjectSlots = widget.slots
        .where((sl) => sl.subjectAssignmentId == s.subjectAssignmentId)
        .toList();

    final simTotal = s.totalLectures + _extraAttend + _extraMiss;
    final simPresent = s.presentCount + _extraAttend;
    final simPct = simTotal > 0 ? (simPresent * 100.0 / simTotal) : s.attendancePct;
    final simEligible = simPct >= s.attendanceThreshold;

    String fmtMark(double? val, double max) {
      if (val == null) return '—';
      final str = val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(2);
      return '$str/${max.toStringAsFixed(max % 1 == 0 ? 0 : 2)}';
    }

    return Scaffold(
      backgroundColor: AcadColors.bg(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Nav Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  CircleIconBtn(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  const DarkModeToggleBtn(),
                  const SizedBox(width: 8),
                  CircleIconBtn(
                    icon: Icons.calculate_outlined,
                    onTap: () => _openSimulatorSheet(s),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Text(
                    s.subjectName,
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      height: 1.12,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.subjectCode} • ${s.facultyName}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: AcadColors.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Giant Attendance % + Lime Pill Badge
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        s.attendancePending ? '—' : simPct.toStringAsFixed(0),
                        style: AcadTheme.displayNum(context, size: 52),
                      ),
                      Padding(
                        padding: EdgeInsets.only(bottom: 7, left: 4),
                        child: Text(
                          '% ATTENDED',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: AcadColors.textMuted(context),
                          ),
                        ),
                      ),
                      const Spacer(),
                      PillBadge(
                        text: s.attendancePending ? 'Pending' : simEligible
                            ? 'Eligible'
                            : 'Below ${s.attendanceThreshold.toInt()}%',
                        icon: simEligible
                            ? Icons.north_east_rounded
                            : Icons.warning_amber_rounded,
                        bgColor:
                            simEligible ? AcadColors.lime : AcadColors.dangerBg,
                        textColor: simEligible
                            ? AcadColors.obsidian
                            : AcadColors.dangerText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Metadata Pill Chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _MetaChip(
                        icon: Icons.access_time_rounded,
                        label: '${s.presentCount}/${s.totalLectures} Lectures',
                      ),
                      _MetaChip(
                        icon: Icons.menu_book_rounded,
                        label: s.subjectType == 'lab' ? 'Lab Course' : 'Theory',
                      ),
                      if (s.isElective)
                        const _MetaChip(
                          icon: Icons.auto_awesome_rounded,
                          label: 'Elective',
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 4-Column Colored-Dot Internal Marks Summary Card
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 16),
                    decoration: BoxDecoration(
                      color: AcadColors.card(context),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AcadColors.border(context)),
                    ),
                    child: Row(
                      children: [
                        _DotStatCol(
                          dotColor: AcadColors.dotLime,
                          value: fmtMark(s.it1, s.maxItMarks),
                          label: 'IT1',
                        ),
                        _DotStatCol(
                          dotColor: AcadColors.dotTeal,
                          value: fmtMark(s.it2, s.maxItMarks),
                          label: 'IT2',
                        ),
                        _DotStatCol(
                          dotColor: AcadColors.dotBlue,
                          value: fmtMark(s.it3, s.maxItMarks),
                          label: 'IT3',
                        ),
                        _DotStatCol(
                          dotColor: AcadColors.dotAmber,
                          value: fmtMark(s.assignment, s.maxAssignmentMarks),
                          label: 'Assign',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Best two IT ${fmtMark(s.bestOfTwoIt, s.maxItMarks)}'
                    '${s.internalSchemePending ? ' · Internal pending /15 (awaiting approved lab rule)' : ' · Internal ${fmtMark(s.totalInternalMarks, s.maxInternalMarks)}'}'
                    '${s.maxFinalExamMarks == null ? '' : ' · Final exam max ${s.maxFinalExamMarks}'}',
                    style: TextStyle(color: AcadColors.textPrimary(context)),
                  ),
                  const SizedBox(height: 20),

                  // Underline Tabs ("Marks" | "Schedule" | "Clearance")
                  Row(
                    children: [
                      _UnderlineTab(
                        label: 'Marks',
                        active: _detailTab == 0,
                        onTap: () => setState(() => _detailTab = 0),
                      ),
                      const SizedBox(width: 22),
                      _UnderlineTab(
                        label: 'Schedule',
                        active: _detailTab == 1,
                        onTap: () => setState(() => _detailTab = 1),
                      ),
                      const SizedBox(width: 22),
                      _UnderlineTab(
                        label: 'Clearance',
                        active: _detailTab == 2,
                        onTap: () => setState(() => _detailTab = 2),
                      ),
                    ],
                  ),
                  Divider(height: 1, color: AcadColors.border(context)),
                  const SizedBox(height: 14),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    child: KeyedSubtree(
                      key: ValueKey(_detailTab),
                      child: Column(
                        children: [
                          if (_detailTab == 0) ...[
                            _BulletRow(
                              dotColor: AcadColors.dotLime,
                              title: 'Internal Test 1 (IT1)',
                              trailing: s.it1 != null
                                  ? '${fmtMark(s.it1, s.maxItMarks)} pts'
                                  : 'Not entered',
                            ),
                            _BulletRow(
                              dotColor: AcadColors.dotTeal,
                              title: 'Internal Test 2 (IT2)',
                              trailing: s.it2 != null
                                  ? '${fmtMark(s.it2, s.maxItMarks)} pts'
                                  : 'Not entered',
                            ),
                            _BulletRow(
                              dotColor: AcadColors.dotBlue,
                              title: 'Internal Test 3 (IT3)',
                              trailing: s.it3 != null
                                  ? '${fmtMark(s.it3, s.maxItMarks)} pts'
                                  : 'Not entered',
                            ),
                            _BulletRow(
                              dotColor: AcadColors.dotAmber,
                              title: 'Assignment Component',
                              trailing: s.assignment != null
                                  ? '${fmtMark(s.assignment, s.maxAssignmentMarks)} pts'
                                  : 'Not entered',
                            ),
                          ] else if (_detailTab == 1) ...[
                            if (subjectSlots.isEmpty)
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Text(
                                  'No recurring slots linked to this assignment.',
                                  style: TextStyle(color: AcadColors.textMuted(context)),
                                ),
                              )
                            else
                              ...subjectSlots.map((slot) => _BulletRow(
                                    dotColor: AcadColors.dotLime,
                                    title:
                                        '${slot.dayName} • Period ${slot.periodNo} (${slot.startTime}–${slot.endTime})',
                                    trailing: 'Room ${slot.room}',
                                  )),
                          ] else ...[
                            _BulletRow(
                              dotColor: AcadColors.dotLime,
                              title: 'Held Lectures Counted',
                              trailing: '${s.totalLectures} classes',
                            ),
                            _BulletRow(
                              dotColor: AcadColors.dotTeal,
                              title: 'Classes Attended',
                              trailing: '${s.presentCount} classes',
                            ),
                            _BulletRow(
                              dotColor: AcadColors.dotRed,
                              title: 'Classes Missed',
                              trailing: '${s.missedLectures} classes',
                            ),
                            _BulletRow(
                              dotColor: AcadColors.dotAmber,
                              title: 'Required University Threshold',
                              trailing: '${s.attendanceThreshold.toInt()}%',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            StickyBottomActionBar(
              leadingIcon: Icons.refresh_rounded,
              onLeadingTap: () => setState(() {
                _extraAttend = 0;
                _extraMiss = 0;
              }),
              ctaLabel: 'What-If Attendance Simulator',
              trailingStat: s.attendancePending ? 'Pending' : '${simPct.toStringAsFixed(0)}%',
              onCtaTap: () => _openSimulatorSheet(s),
            ),
          ],
        ),
      ),
    );
  }

  void _openSimulatorSheet(StudentSubjectReport s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AcadColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final simTotal = s.totalLectures + _extraAttend + _extraMiss;
          final simPresent = s.presentCount + _extraAttend;
          final simPct =
              simTotal > 0 ? (simPresent * 100.0 / simTotal) : s.attendancePct;
          final eligible = simPct >= s.attendanceThreshold;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Attendance Simulator',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    PillBadge(
                      text: s.attendancePending ? 'Pending' : '${simPct.toStringAsFixed(1)}%',
                      bgColor: eligible ? AcadColors.lime : AcadColors.dangerBg,
                      textColor: eligible
                          ? AcadColors.obsidian
                          : AcadColors.dangerText,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Attend next classes',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Row(
                      children: [
                        IconButton(
                          onPressed: _extraAttend > 0
                              ? () {
                                  setState(() => _extraAttend--);
                                  setSheetState(() {});
                                }
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$_extraAttend',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        IconButton(
                          onPressed: () {
                            setState(() => _extraAttend++);
                            setSheetState(() {});
                          },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Miss next classes',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Row(
                      children: [
                        IconButton(
                          onPressed: _extraMiss > 0
                              ? () {
                                  setState(() => _extraMiss--);
                                  setSheetState(() {});
                                }
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$_extraMiss',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        IconButton(
                          onPressed: () {
                            setState(() => _extraMiss++);
                            setSheetState(() {});
                          },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AcadColors.card(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AcadColors.border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AcadColors.textPrimary(context)),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AcadColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _DotStatCol extends StatelessWidget {
  final Color dotColor;
  final String value;
  final String label;

  const _DotStatCol({
    required this.dotColor,
    required this.value,
    required this.label,
  });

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
                decoration:
                    BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AcadColors.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: AcadColors.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnderlineTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _UnderlineTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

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
                fontSize: 14.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AcadColors.textPrimary(context) : AcadColors.textMuted(context),
              ),
            ),
          ),
          Container(
            height: 2.5,
            width: 54,
            decoration: BoxDecoration(
              color: active ? Theme.of(context).colorScheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletRow extends StatelessWidget {
  final Color dotColor;
  final String title;
  final String trailing;

  const _BulletRow({
    required this.dotColor,
    required this.title,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AcadColors.border(context))),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            trailing,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AcadColors.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}
