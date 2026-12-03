import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

/// Matches the Right Dark Screen of the reference image ("Insights"):
/// Deep obsidian canvas with subtle olive radial top glow, segmented lime period switcher,
/// giant hero number, interactive bar chart with floating white pill tooltip,
/// 3 circular progress rings, and 2 bottom metric tiles.
class StudentInsightsScreen extends StatefulWidget {
  final StudentReport report;
  final AcademicTerm? term;
  final VoidCallback onBack;

  const StudentInsightsScreen({
    super.key,
    required this.report,
    required this.term,
    required this.onBack,
  });

  @override
  State<StudentInsightsScreen> createState() => _StudentInsightsScreenState();
}

class _StudentInsightsScreenState extends State<StudentInsightsScreen> {
  int _mode = 0; // 0: Attendance, 1: Internals, 2: Clearance

  @override
  Widget build(BuildContext context) {
    final r = widget.report;

    final chartData = r.subjects.map((s) {
      if (_mode == 1) {
        final avgIt = s.totalInternalMarks ?? 0;
        final pct = (avgIt / s.maxInternalMarks) * 100;
        return BarChartDatum(
          label: s.shortName,
          value: pct,
          tooltipText: s.totalInternalMarks != null
              ? '${s.totalInternalMarks!.toStringAsFixed(1)}/${s.maxInternalMarks.toInt()}'
              : 'Pending',
          detailText:
              '${s.subjectName} · Internal ${s.totalInternalMarks != null ? '${s.totalInternalMarks!.toStringAsFixed(1)} / ${s.maxInternalMarks.toInt()}' : 'Pending'}',
        );
      }
      if (_mode == 2) {
        final statusText = s.attendancePending
            ? 'Pending'
            : (s.isEligible ? 'Eligible' : 'Shortage');
        return BarChartDatum(
          label: s.shortName,
          value: s.attendancePct,
          tooltipText: s.attendancePending
              ? 'Pending'
              : '${s.attendancePct.toStringAsFixed(0)}%',
          detailText:
              '${s.subjectName} · $statusText (${s.presentCount}/${s.totalLectures} lectures vs ${r.threshold.toInt()}% min)',
        );
      }
      return BarChartDatum(
        label: s.shortName,
        value: s.attendancePct,
        tooltipText:
            s.attendancePending ? 'Pending' : '${s.attendancePct.toStringAsFixed(0)}%',
        detailText:
            '${s.subjectName} · ${s.presentCount}/${s.totalLectures} lectures (${s.attendancePending ? 'Pending' : '${s.attendancePct.toStringAsFixed(1)}%'})',
      );
    }).toList();

    final internalPct = r.internalMarksPct;
    final assignments = r.subjects.where((s) => s.assignment != null);
    final assignPct = assignments.isEmpty ? null :
        assignments.fold<double>(0, (sum, s) => sum + s.assignment! / s.maxAssignmentMarks) /
        assignments.length * 100;

    final clearancePct = r.subjects.isEmpty
        ? 0.0
        : (r.eligibleSubjectsCount * 100.0 / r.subjects.length);

    final isDark = AcadColors.isDark(context);
    return Container(
      decoration: isDark
          ? const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.6, -0.9),
                radius: 1.1,
                colors: [AcadColors.darkGlowTop, AcadColors.darkCanvas],
              ),
            )
          : const BoxDecoration(color: AcadColors.canvasLight),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            Row(
              children: [
                CircleIconBtn(
                  icon: Icons.arrow_back_rounded,
                  onTap: widget.onBack,
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      'Insights',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AcadColors.textPrimary(context),
                      ),
                    ),
                  ),
                ),
                const DarkModeToggleBtn(),
              ],
            ),
            const SizedBox(height: 18),

            // Segmented Switcher (Attendance | Marks | Clearance)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AcadColors.card(context),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AcadColors.border(context)),
              ),
              child: Row(
                children: ['Attendance', 'Internals', 'Clearance']
                    .asMap()
                    .entries
                    .map((entry) {
                  final active = entry.key == _mode;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _mode = entry.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: active
                              ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? (isDark
                                    ? AcadColors.obsidian
                                    : AcadColors.lime)
                                : AcadColors.textMuted(context),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 22),

            Text(
              '${widget.term?.label.toUpperCase() ?? 'ACTIVE TERM'} • ${r.student.rollNo}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AcadColors.textMuted(context),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _mode == 1
                      ? (internalPct == null ? '—' : '${internalPct.toStringAsFixed(1)}%')
                      : _mode == 2
                      ? '${r.eligibleSubjectsCount}/${r.subjects.length}'
                      : r.attendancePending
                      ? '—'
                      : '${r.overallAttendancePct.toStringAsFixed(1)}%',
                  style: AcadTheme.displayNum(context, size: 46),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text(
                      _mode == 1
                          ? 'internal avg'
                          : _mode == 2
                          ? 'subjects cleared (${clearancePct.toStringAsFixed(0)}%)'
                          : 'overall',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AcadColors.textMuted(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AcadColors.card(context),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AcadColors.border(context)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.trending_up_rounded,
                      size: 14,
                      color: isDark ? AcadColors.lime : AcadColors.limeDeep,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        r.pendingSubjectsCount > 0
                            ? '${r.pendingSubjectsCount} subject(s) awaiting verification'
                            : r.shortageSubjectsCount == 0
                            ? 'On pace for exam clearance (${r.threshold.toInt()}% min)'
                            : '${r.shortageSubjectsCount} subject(s) need attendance recovery',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AcadColors.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            InteractiveDarkBarChart(
              title: _mode == 1
                  ? 'Subject Internals'
                  : _mode == 2
                  ? 'Clearance vs ${r.threshold.toInt()}% Min'
                  : 'Subject Attendance',
              subtitle: _mode == 1
                  ? (internalPct == null ? 'Pending' : 'Avg ${internalPct.toStringAsFixed(0)}%')
                  : _mode == 2
                  ? '${r.eligibleSubjectsCount}/${r.subjects.length} Eligible'
                  : (r.attendancePending ? 'Pending' : 'Avg ${r.overallAttendancePct.toStringAsFixed(0)}%'),
              thresholdValue: _mode == 1 ? null : r.threshold,
              data: chartData,
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: CircularRingGauge(
                    percent: r.overallAttendancePct,
                    centerText: r.attendancePending ? '—' : '${r.overallAttendancePct.toStringAsFixed(0)}%',
                    label: 'Attendance',
                    color: AcadColors.lime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: internalPct ?? 0,
                    centerText: internalPct == null ? '—' : '${internalPct.toStringAsFixed(0)}%',
                    label: 'Internal Avg',
                    color: AcadColors.dotTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: clearancePct,
                    centerText: '${clearancePct.toStringAsFixed(0)}%',
                    label: 'Clearance',
                    color: AcadColors.dotBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _DarkMiniTile(
                    icon: Icons.check_circle_outline_rounded,
                    iconColor: AcadColors.lime,
                    label: 'Attended',
                    value: '${r.totalPresent}',
                    sub: '/${r.totalLectures}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DarkMiniTile(
                    icon: Icons.assignment_turned_in_outlined,
                    iconColor: AcadColors.dotTeal,
                    label: 'Assign Avg',
                    value: assignPct?.toStringAsFixed(0) ?? '—',
                    sub: assignPct == null ? '' : '%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadColors.card(context),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AcadColors.border(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _mode == 1 ? 'Subject Marks Summary' : 'Subject Standing',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AcadColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...r.subjects.map((s) {
                    final rightValue = _mode == 1
                        ? (s.totalInternalMarks != null
                            ? '${s.totalInternalMarks!.toStringAsFixed(1)}/${s.maxInternalMarks.toInt()}'
                            : 'Pending')
                        : (s.attendancePending
                            ? 'Pending'
                            : '${s.attendancePct.toStringAsFixed(1)}%');
                    final statusColor = _mode == 1
                        ? AcadColors.dotTeal
                        : (s.attendancePending
                            ? AcadColors.textMuted(context)
                            : (s.isEligible ? AcadColors.dotTeal : AcadColors.dotRed));
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AcadColors.darkCardInner
                                  : AcadColors.cardSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              s.shortName,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AcadColors.textPrimary(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              s.subjectName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: AcadColors.textMuted(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            rightValue,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DarkMiniTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;

  const _DarkMiniTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AcadColors.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AcadColors.border(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AcadColors.cardMuted(context),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: AcadColors.textMuted(context),
                  ),
                ),
                const SizedBox(height: 2),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: value,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AcadColors.textPrimary(context),
                        ),
                      ),
                      TextSpan(
                        text: ' $sub',
                        style: TextStyle(
                          fontSize: 12,
                          color: AcadColors.textMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
