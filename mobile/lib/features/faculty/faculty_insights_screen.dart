import '../../core/widgets/csv_workflow.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class FacultyInsightsScreen extends StatefulWidget {
  final ApiClient api;
  final List<SubjectAssignmentItem> assignments;
  final VoidCallback onBack;
  final int revision;

  const FacultyInsightsScreen({
    super.key,
    required this.api,
    required this.assignments,
    required this.onBack,
    this.revision = 0,
  });

  @override
  State<FacultyInsightsScreen> createState() => _FacultyInsightsScreenState();
}

class _FacultyInsightsScreenState extends State<FacultyInsightsScreen> {
  int? _assignId;
  int _chartMode = 0; // 0: Distribution, 1: Marks Avg
  ClassStats? _stats;
  bool _loading = false;
  int _request = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.assignments.isNotEmpty) {
      _assignId = widget.assignments.first.id;
      _loadStats(_assignId!);
    }
  }

  @override
  void didUpdateWidget(covariant FacultyInsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision != oldWidget.revision && _assignId != null) {
      _loadStats(_assignId!);
    }
  }

  Future<void> _loadStats(int id) async {
    final request = ++_request;
    setState(() { _loading = true; _error = null; });
    try {
      final s = await widget.api.getClassStats(id);
      if (mounted && request == _request) setState(() => _stats = s);
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = e.toString());
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _exportCsv() async {
    if (_assignId == null) return;
    try {
      final csv = await widget.api.exportAssignmentCsv(_assignId!);
      if (!mounted) return;
      await offerCsvFile(context, 'class_report_$_assignId.csv', csv);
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
    final internalPct =
        s?.internalAvg == null ? 0.0 : (s!.internalAvg! / s.maxInternalMarks * 100.0);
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
                  label: 'Best 2',
                  value: s.bestOfTwoAvg ?? 0,
                  tooltipText: s.bestOfTwoAvg?.toStringAsFixed(1) ?? 'Pending',
                ),
                BarChartDatum(
                  label: 'Asgn',
                  value: s.assignmentAvg ?? 0,
                  tooltipText: s.assignmentAvg?.toStringAsFixed(1) ?? 'N/A',
                ),
              ]);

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
                      'Class Insights',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AcadColors.textPrimary(context),
                      ),
                    ),
                  ),
                ),
                const DarkModeToggleBtn(),
                const SizedBox(width: 8),
                CircleIconBtn(
                  icon: Icons.download_rounded,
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
                    onTap: active ? null : () {
                      setState(() { _assignId = a.id; _stats = null; });
                      _loadStats(a.id);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: active
                            ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                            : AcadColors.card(context),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: active
                              ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                              : AcadColors.border(context),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        a.shortTag,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? (isDark ? AcadColors.obsidian : AcadColors.lime)
                              : AcadColors.textMuted(context),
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
                color: AcadColors.card(context),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AcadColors.border(context)),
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
                          color: active
                              ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 12.5,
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
            const SizedBox(height: 20),
            if (_error != null && s != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_loading && s == null)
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
                    Text(
                      _error ?? 'No class statistics available yet.',
                      style: TextStyle(color: AcadColors.textMuted(context)),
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
              Text(
                'CLASS ATTENDANCE AVERAGE',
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
                    s.pendingCount == s.totalStudents ? '—' : '${s.averageAttendancePct.toStringAsFixed(1)}%',
                    style: AcadTheme.displayNum(context, size: 46),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text(
                      '${s.eligibleCount}/${s.totalStudents} eligible'
                      '${s.pendingCount > 0 ? ' · ${s.pendingCount} pending' : ''}',
                      style: TextStyle(
                        fontSize: 14,
                        color: AcadColors.textMuted(context),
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
                      percent: internalPct,
                      centerText: s.internalAvg == null ? '—' : '${internalPct.toStringAsFixed(0)}%',
                      label: s.internalSchemePending ? 'Pending /15' : 'Internal Avg',
                      color: AcadColors.dotTeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CircularRingGauge(
                      percent: assignPct,
                      centerText: s.assignmentAvg == null ? '—' : '${assignPct.toStringAsFixed(0)}%',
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
                        color: AcadColors.card(context),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.border(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Eligible Students',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AcadColors.textMuted(context))),
                          const SizedBox(height: 4),
                          Text(
                            '${s.eligibleCount}',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AcadColors.lime
                                  : AcadColors.dotTeal,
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
                        color: AcadColors.card(context),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.border(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Below Threshold',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AcadColors.textMuted(context))),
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
