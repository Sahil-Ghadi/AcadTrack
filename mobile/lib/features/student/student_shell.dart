import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/models/attendance_streaks.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/timetable_views.dart';
import 'student_subject_detail_screen.dart';
import 'student_insights_screen.dart';
import 'student_streaks_screen.dart';

class StudentShell extends StatefulWidget {
  final ApiClient api;
  const StudentShell({super.key, required this.api});

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _tabIndex = 0; // 0: Today, 1: Timetable, 2: Insights, 3: Profile
  DateTime _selectedDate = DateTime.now();
  StudentReport? _report;
  AcademicTerm? _term;
  List<TimetableSlot> _slots = [];
  bool _loading = true;
  bool _hasLoaded = false;
  int _loadVersion = 0;
  String? _error;
  AttendanceStreaks? _streaks;
  bool _loadingStreaks = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (_tabIndex == 0 && ModalRoute.of(context)?.isCurrent == true) {
        _loadStreaks();
      }
    });
    _loadData();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _loadStreaks() async {
    if (_loadingStreaks) return;
    setState(() => _loadingStreaks = true);
    try {
      final streaks = await widget.api.getMyStreaks();
      if (mounted) setState(() => _streaks = streaks);
    } catch (_) {
      // The card still opens the streak screen, where the request can be retried.
    } finally {
      if (mounted) setState(() => _loadingStreaks = false);
    }
  }

  Future<void> _loadData() async {
    _loadStreaks();
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.getMyReport(),
        widget.api.getCurrentTerm(),
      ]);
      final report = results[0] as StudentReport;
      final term = results[1] as AcademicTerm?;
      final slots = await widget.api.listTimetableSlots(
        sectionId: report.student.sectionId,
        termId: term?.id,
      );
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _hasLoaded = true;
        _report = report;
        _term = term;
        _slots = slots;
      });
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      if (_hasLoaded) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      } else {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted && version == _loadVersion) setState(() => _loading = false);
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning,';
    if (h < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AcadColors.bg(context),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: _loading && !_hasLoaded
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _error != null
                ? _ErrorView(message: _error!, onRetry: _loadData)
                : DashboardTabs(
                    index: _tabIndex,
                    builders: [
                      _buildTodayTab,
                      _buildScheduleTab,
                      () => StudentInsightsScreen(
                        report: _report!,
                        term: _term,
                        onBack: () => setState(() => _tabIndex = 0),
                      ),
                      _buildProfileTab,
                    ],
                  ),
        bottomNavigationBar: FloatingPillNavBar(
          currentIndex: _tabIndex,
          onSelectTab: (i) => setState(() => _tabIndex = i),
          tabs: const [
            NavTabItem(label: 'Today', icon: Icons.home_outlined),
            NavTabItem(label: 'Schedule', icon: Icons.calendar_today_outlined),
            NavTabItem(label: 'Insights', icon: Icons.auto_awesome_outlined),
            NavTabItem(label: 'Profile', icon: Icons.assignment_outlined),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayTab() {
    final r = _report!;
    final theorySubjects =
        r.subjects.where((s) => s.subjectType == 'theory').toList();
    final labSubjects =
        r.subjects.where((s) => s.subjectType == 'lab').toList();
    double? avgPct(List<StudentSubjectReport> subjects) {
      final assessed = subjects.where((s) => !s.attendancePending).toList();
      if (assessed.isEmpty) return null;
      return assessed.fold<double>(0, (sum, s) => sum + s.attendancePct) / assessed.length;
    }
    final theoryPct = avgPct(theorySubjects);
    final labPct = avgPct(labSubjects);

    final internalPct = r.internalMarksPct;

    final selectedDow = _selectedDate.weekday; // 1=Mon..7=Sun
    final daySlots = _slots
        .where((s) => s.dayOfWeek == selectedDow)
        .toList()
      ..sort((a, b) => a.periodNo.compareTo(b.periodNo));

    final shortage = r.subjects.where((s) => !s.attendancePending && !s.isEligible).toList();
    final coachMsg = shortage.isNotEmpty
        ? '${shortage.first.subjectCode} is at ${shortage.first.attendancePct.toStringAsFixed(1)}%. Attend the next sessions to recover above ${r.threshold.toInt()}%.'
        : r.pendingSubjectsCount > 0
        ? '${r.pendingSubjectsCount} subject(s) have pending attendance verification.'
        : 'All ${r.subjects.length} subjects meet the ${r.threshold.toInt()}% university threshold. Tap to inspect subject breakdown.';

    return RefreshIndicator(
      onRefresh: () async { if (!_loading) await _loadData(); },
      color: Theme.of(context).colorScheme.primary,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            GreetingHeader(
              greeting: _greeting(),
              name: r.student.fullName,
              roleBadge: r.student.rollNo,
              limeIcon: Icons.bolt_rounded,
              onLimeTap: () => setState(() => _tabIndex = 2),
              menuIcon: Icons.refresh_rounded,
              onMenuTap: () { if (!_loading) _loadData(); },
            ),
            const SizedBox(height: 16),
            DayStripCalendar(
              selectedDate: _selectedDate,
              onSelectDate: (d) => setState(() => _selectedDate = d),
            ),
            const SizedBox(height: 16),
            HeroLimeCard(
              overline: 'Attendance Overall',
              badgeText: r.pendingSubjectsCount > 0
                  ? '${r.pendingSubjectsCount} Pending'
                  : r.shortageSubjectsCount == 0
                  ? 'All Eligible'
                  : '${r.shortageSubjectsCount} Below ${r.threshold.toInt()}%',
              badgeIcon: r.shortageSubjectsCount == 0
                  ? Icons.verified_rounded
                  : Icons.warning_amber_rounded,
              primaryValue: r.attendancePending ? '—' : '${r.overallAttendancePct.toStringAsFixed(1)}%',
              primaryUnit: 'present',
              secondaryCaption: r.attendancePending ? 'Awaiting verification' : 'of ${r.threshold.toInt()}% goal',
              progress: r.overallAttendancePct / 100.0,
              footerStats: [
                HeroFooterStat(
                    label: 'Attended', value: '${r.totalPresent} cls'),
                HeroFooterStat(label: 'Missed', value: '${r.totalMissed} cls'),
                HeroFooterStat(
                    label: 'Clearance',
                    value:
                        '${r.eligibleSubjectsCount}/${r.subjects.length} subj'),
              ],
              onTap: () => setState(() => _tabIndex = 2),
            ),
            const SizedBox(height: 14),
            StudentStreakCard(
              streaks: _streaks,
              loading: _loadingStreaks,
              onTap: () async {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudentStreaksScreen(api: widget.api),
                  ),
                );
                if (mounted) _loadStreaks();
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CompactStatCard(
                    label: 'Theory',
                    value: theoryPct == null ? '—' : '${theoryPct.toStringAsFixed(0)}%',
                    target: '/100%',
                    progress: (theoryPct ?? 0) / 100,
                    barColor: AcadColors.dotLime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Labs',
                    value: labPct == null ? '—' : '${labPct.toStringAsFixed(0)}%',
                    target: '/100%',
                    progress: (labPct ?? 0) / 100,
                    barColor: AcadColors.dotTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Internal Avg',
                    value: internalPct?.toStringAsFixed(0) ?? '—',
                    target: internalPct == null ? '' : '%',
                    progress: (internalPct ?? 0) / 100,
                    barColor: AcadColors.dotBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DarkCoachBanner(
              tag: 'AcadTrack Coach',
              message: coachMsg,
              icon: shortage.isNotEmpty
                  ? Icons.trending_up_rounded
                  : Icons.verified_rounded,
              onTap: () {
                if (r.subjects.isNotEmpty) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentSubjectDetailScreen(
                        subject: shortage.isNotEmpty
                            ? shortage.first
                            : r.subjects.first,
                        slots: _slots,
                      ),
                    ),
                  );
                }
              },
            ),
            if (daySlots.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Classes on ${daySlots.first.dayName}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _tabIndex = 1),
                    child: Text(
                      'See plan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AcadColors.textMuted(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: daySlots.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final slot = daySlots[i];
                    return Container(
                      width: 190,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AcadColors.card(context),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.border(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              PillBadge(
                                text: slot.subjectCode,
                                bgColor: AcadColors.cardMuted(context),
                              ),
                              Text(
                                slot.room,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AcadColors.textMuted(context),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${slot.startTime} – ${slot.endTime} • P${slot.periodNo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Enrolled Subjects',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  '${r.subjects.length} courses',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AcadColors.textMuted(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...r.subjects.map((sub) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SubjectCard(
                    subject: sub,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StudentSubjectDetailScreen(
                          subject: sub,
                          slots: _slots,
                        ),
                      ),
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleTab() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weekly Timetable',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    'Section ${_report?.student.sectionName ?? ''} • ${_term?.label ?? 'Active Term'}',
                    style: TextStyle(
                        fontSize: 12.5, color: AcadColors.textMuted(context)),
                  ),
                ],
              ),
              Row(
                children: [
                  const DarkModeToggleBtn(size: 40),
                  const SizedBox(width: 8),
                  CircleIconBtn(
                      icon: Icons.refresh_rounded, size: 40, onTap: _loadData),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          StructuredTimetableView(
            slots: _slots,
            initialDayOfWeek: _selectedDate.weekday,
          ),
        ],
      ),
    );
  }

  Widget _buildProfileTab() {
    final s = _report!.student;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          const Text(
            'Student Profile',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AcadColors.obsidian,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PillBadge(text: s.rollNo),
                const SizedBox(height: 12),
                Text(
                  s.fullName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${s.programName} • ${s.departmentName}',
                  style: const TextStyle(
                    color: AcadColors.darkTextMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    PillBadge(
                      text: 'Section ${s.sectionName}',
                      bgColor: AcadColors.darkCardInner,
                      textColor: Colors.white,
                    ),
                    const SizedBox(width: 8),
                    if (s.labGroupName != null)
                      PillBadge(
                        text: 'Lab ${s.labGroupName}',
                        bgColor: AcadColors.darkCardInner,
                        textColor: Colors.white,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProfileActionTile(
            icon: Icons.dns_outlined,
            title: 'Backend API Endpoint',
            subtitle: widget.api.baseUrl,
            onTap: () => showServerConfigDialog(
              context,
              currentUrl: widget.api.baseUrl,
              onSave: (u) => widget.api.setBaseUrl(u),
            ),
          ),
          const SizedBox(height: 10),
          _ProfileActionTile(
            icon: Icons.logout_rounded,
            title: 'Sign Out',
            subtitle: widget.api.user?.email ?? '',
            danger: true,
            onTap: () => widget.api.logout(),
          ),
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final StudentSubjectReport subject;
  final VoidCallback onTap;

  const _SubjectCard({required this.subject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final eligible = subject.isEligible;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AcadColors.card(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AcadColors.border(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PillBadge(
                  text: subject.subjectCode,
                  bgColor: AcadColors.cardMuted(context),
                  textColor: AcadColors.textPrimary(context),
                ),
                const SizedBox(width: 6),
                PillBadge(
                  text: subject.subjectType == 'lab' ? 'Lab' : 'Theory',
                  bgColor: AcadColors.cardMuted(context),
                  textColor: AcadColors.textMuted(context),
                ),
                const Spacer(),
                PillBadge(
                  text: subject.attendancePending ? 'Pending' : eligible
                      ? '${subject.attendancePct.toStringAsFixed(0)}% • Eligible'
                      : '${subject.attendancePct.toStringAsFixed(0)}% • Shortage',
                  bgColor: eligible ? AcadColors.lime : AcadColors.dangerBg,
                  textColor:
                      eligible ? AcadColors.obsidian : AcadColors.dangerText,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subject.subjectName,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${subject.facultyName} • ${subject.presentCount}/${subject.totalLectures} lectures',
                        style: TextStyle(
                          fontSize: 12,
                          color: AcadColors.textMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AcadColors.textMuted(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (subject.attendancePct / 100).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AcadColors.cardMuted(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                  eligible ? AcadColors.dotLime : AcadColors.dotRed,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool danger;
  final VoidCallback onTap;

  const _ProfileActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.danger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AcadColors.card(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AcadColors.border(context)),
        ),
        child: Row(
          children: [
            CircleIconBtn(
              icon: icon,
              fillColor: danger ? AcadColors.dangerBg : AcadColors.cardMuted(context),
              iconColor: danger ? AcadColors.dangerText : AcadColors.textPrimary(context),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color:
                          danger ? Theme.of(context).colorScheme.error : AcadColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AcadColors.textMuted(context)),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AcadColors.textMuted(context)),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 42, color: AcadColors.dotRed),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: AcadColors.textMuted(context)),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AcadColors.obsidian,
                foregroundColor: AcadColors.lime,
              ),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
