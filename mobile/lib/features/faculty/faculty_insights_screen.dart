import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class FacultyInsightsScreen extends StatefulWidget {
  final ApiClient api;
  final List<SubjectAssignmentItem> assignments;
  final VoidCallback onBack;

  const FacultyInsightsScreen({
    super.key,
    required this.api,
    required this.assignments,
    required this.onBack,
  });

  @override
  State<FacultyInsightsScreen> createState() => _FacultyInsightsScreenState();
}

class _FacultyInsightsScreenState extends State<FacultyInsightsScreen> {
  int? _assignId;
  int _chartMode = 0; // 0: Distribution, 1: Marks Avg
  ClassStats? _stats;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.assignments.isNotEmpty) {
      _assignId = widget.assignments.first.id;
      _loadStats(_assignId!);
    }
  }

  Future<void> _loadStats(int id) async {
    setState(() => _loading = true);
    try {
      final s = await widget.api.getClassStats(id);
      if (mounted) setState(() => _stats = s);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportCsv() async {
    if (_assignId == null) return;
    try {
      final csv = await widget.api.exportAssignmentCsv(_assignId!);
      if (!mounted) return;
      await showCsvExportModal(
        context,
        title: 'Class Report CSV',
        csvContent: csv,
        onCopy: () {
          Clipboard.setData(ClipboardData(text: csv));
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('CSV copied to clipboard')),
          );
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    final eligiblePct = (s == null || s.totalStudents == 0)
        ? 0.0
        : (s.eligibleCount * 100.0 / s.totalStudents);
    final it1Pct =
        s?.it1Avg == null ? 0.0 : (s!.it1Avg! / s.maxItMarks * 100.0);
    final assignPct = s?.assignmentAvg == null
        ? 0.0
        : (s!.assignmentAvg! / s.maxAssignmentMarks * 100.0);

    final chartData = s == null
        ? <BarChartDatum>[]
        : (_chartMode == 0
            ? [
                BarChartDatum(
                  label: '<50%',
                  value: s.under50.toDouble(),
                  tooltipText: '${s.under50} std',
                ),
                BarChartDatum(
                  label: '50-75',
                  value: s.fiftyTo75.toDouble(),
                  tooltipText: '${s.fiftyTo75} std',
                ),
                BarChartDatum(
                  label: '75-85',
                  value: s.seventyFiveTo85.toDouble(),
                  tooltipText: '${s.seventyFiveTo85} std',
                ),
                BarChartDatum(
                  label: '85%+',
                  value: s.above85.toDouble(),
                  tooltipText: '${s.above85} std',
                ),
              ]
            : [
                BarChartDatum(
                  label: 'IT1',
                  value: s.it1Avg ?? 0,
                  tooltipText: s.it1Avg?.toStringAsFixed(1) ?? 'N/A',
                ),
                BarChartDatum(
                  label: 'IT2',
                  value: s.it2Avg ?? 0,
                  tooltipText: s.it2Avg?.toStringAsFixed(1) ?? 'N/A',
                ),
                BarChartDatum(
                  label: 'IT3',
                  value: s.it3Avg ?? 0,
                  tooltipText: s.it3Avg?.toStringAsFixed(1) ?? 'N/A',
                ),
                BarChartDatum(
                  label: 'Asgn',
                  value: s.assignmentAvg ?? 0,
                  tooltipText: s.assignmentAvg?.toStringAsFixed(1) ?? 'N/A',
                ),
              ]);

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
                      'Class Insights',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AcadColors.darkTextPrimary,
                      ),
                    ),
                  ),
                ),
                CircleIconBtn(
                  icon: Icons.download_rounded,
                  dark: true,
                  onTap: _exportCsv,
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.assignments.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final a = widget.assignments[i];
                  final active = a.id == _assignId;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _assignId = a.id);
                      _loadStats(a.id);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: active ? AcadColors.lime : AcadColors.darkCard,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color:
                              active ? AcadColors.lime : AcadColors.darkBorder,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        a.shortTag,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? AcadColors.obsidian
                              : AcadColors.darkTextMuted,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AcadColors.darkCard,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AcadColors.darkBorder),
              ),
              child: Row(
                children: ['Attendance Brackets', 'Marks Averages']
                    .asMap()
                    .entries
                    .map((entry) {
                  final active = entry.key == _chartMode;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _chartMode = entry.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: active ? AcadColors.lime : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 12.5,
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
            const SizedBox(height: 20),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: CircularProgressIndicator(color: AcadColors.lime),
                ),
              )
            else if (s == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    const Text(
                      'No class statistics available yet.',
                      style: TextStyle(color: AcadColors.darkTextMuted),
                    ),
                    const SizedBox(height: 12),
                    if (_assignId != null)
                      OutlinedButton(
                        onPressed: () => _loadStats(_assignId!),
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              )
            else ...[
              const Text(
                'CLASS ATTENDANCE AVERAGE',
                style: TextStyle(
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
                    '${s.averageAttendancePct.toStringAsFixed(1)}%',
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
                      '${s.eligibleCount}/${s.totalStudents} eligible',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AcadColors.darkTextMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              InteractiveDarkBarChart(
                title: _chartMode == 0
                    ? 'Attendance Brackets'
                    : 'Component Averages',
                subtitle: '${s.totalStudents} students',
                maxValue: _chartMode == 0
                    ? (s.totalStudents > 0 ? s.totalStudents.toDouble() : 10)
                    : s.maxItMarks,
                data: chartData,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CircularRingGauge(
                      percent: eligiblePct,
                      centerText: '${eligiblePct.toStringAsFixed(0)}%',
                      label: 'Eligible',
                      color: AcadColors.lime,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CircularRingGauge(
                      percent: it1Pct,
                      centerText: '${it1Pct.toStringAsFixed(0)}%',
                      label: 'IT1 Avg',
                      color: AcadColors.dotTeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CircularRingGauge(
                      percent: assignPct,
                      centerText: '${assignPct.toStringAsFixed(0)}%',
                      label: 'Assign Avg',
                      color: AcadColors.dotBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AcadColors.darkCard,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.darkBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Eligible Students',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AcadColors.darkTextMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '${s.eligibleCount}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AcadColors.lime,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AcadColors.darkCard,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.darkBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Below Threshold',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AcadColors.darkTextMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '${s.belowThresholdCount}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AcadColors.dotRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
