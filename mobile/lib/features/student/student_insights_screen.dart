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
  int _mode = 0; // 0: Attendance, 1: IT Marks, 2: Clearance

  @override
  Widget build(BuildContext context) {
    final r = widget.report;

    final chartData = r.subjects.map((s) {
      if (_mode == 1) {
        final avgIt = s.averageItScore ?? 0;
        final pct = (avgIt / s.maxItMarks) * 100;
        return BarChartDatum(
          label: s.subjectCode.replaceFirst('CO', ''),
          value: pct,
          tooltipText: s.averageItScore != null
              ? '${s.averageItScore!.toStringAsFixed(1)}/${s.maxItMarks.toInt()}'
              : 'N/A',
        );
      }
      return BarChartDatum(
        label: s.subjectCode.replaceFirst('CO', ''),
        value: s.attendancePct,
        tooltipText: '${s.attendancePct.toStringAsFixed(0)}%',
      );
    }).toList();

    final itValues = r.subjects
        .expand((s) => [s.it1, s.it2, s.it3].whereType<double>())
        .toList();
    final itPct = itValues.isEmpty
        ? 0.0
        : (itValues.reduce((a, b) => a + b) / itValues.length) / 20.0 * 100.0;

    final assignValues =
        r.subjects.map((s) => s.assignment).whereType<double>().toList();
    final assignPct = assignValues.isEmpty
        ? 0.0
        : (assignValues.reduce((a, b) => a + b) / assignValues.length) /
            10.0 *
            100.0;

    final clearancePct = r.subjects.isEmpty
        ? 0.0
        : (r.eligibleSubjectsCount * 100.0 / r.subjects.length);

    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.6, -0.9),
          radius: 1.1,
          colors: [AcadColors.darkGlowTop, AcadColors.darkCanvas],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            Row(
              children: [
                CircleIconBtn(
                  icon: Icons.arrow_back_rounded,
                  dark: true,
                  onTap: widget.onBack,
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      'Insights',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AcadColors.darkTextPrimary,
                      ),
                    ),
                  ),
                ),
                CircleIconBtn(
                  icon: Icons.calendar_today_rounded,
                  dark: true,
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Segmented Switcher (Attendance | Marks | Clearance)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AcadColors.darkCard,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AcadColors.darkBorder),
              ),
              child: Row(
                children: ['Attendance', 'IT Marks', 'Clearance']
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
                          color: active ? AcadColors.lime : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? AcadColors.obsidian
                                : AcadColors.darkTextMuted,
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
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AcadColors.darkTextMuted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _mode == 1
                      ? '${itPct.toStringAsFixed(1)}%'
                      : '${r.overallAttendancePct.toStringAsFixed(1)}%',
                  style: AcadTheme.displayNum(
                    context,
                    size: 46,
                    color: AcadColors.darkTextPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    _mode == 1 ? 'IT score avg' : 'overall',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AcadColors.darkTextMuted,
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
                  color: AcadColors.darkCardInner,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AcadColors.darkBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.trending_up_rounded,
                        size: 14, color: AcadColors.lime),
                    const SizedBox(width: 6),
                    Text(
                      r.shortageSubjectsCount == 0
                          ? 'On pace for exam clearance (${r.threshold.toInt()}% min)'
                          : '${r.shortageSubjectsCount} subject(s) need attendance recovery',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AcadColors.darkTextPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            InteractiveDarkBarChart(
              title: _mode == 1 ? 'Subject IT Scores' : 'Subject Attendance',
              subtitle:
                  'Avg ${(_mode == 1 ? itPct : r.overallAttendancePct).toStringAsFixed(0)}%',
              data: chartData,
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: CircularRingGauge(
                    percent: r.overallAttendancePct,
                    centerText: '${r.overallAttendancePct.toStringAsFixed(0)}%',
                    label: 'Attendance',
                    color: AcadColors.lime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: itPct,
                    centerText: '${itPct.toStringAsFixed(0)}%',
                    label: 'IT Avg',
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
                    value: (assignPct / 10).toStringAsFixed(1),
                    sub: '/10',
                  ),
                ),
              ],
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
        color: AcadColors.darkCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AcadColors.darkBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AcadColors.darkCardInner,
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
                  style: const TextStyle(
                    fontSize: 12,
                    color: AcadColors.darkTextMuted,
                  ),
                ),
                const SizedBox(height: 2),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: value,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AcadColors.darkTextPrimary,
                        ),
                      ),
                      TextSpan(
                        text: ' $sub',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AcadColors.darkTextMuted,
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
