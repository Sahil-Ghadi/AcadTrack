import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';
import 'student_subject_detail_screen.dart';
import 'student_insights_screen.dart';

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
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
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
      if (!mounted) return;
      setState(() {
        _report = report;
        _term = term;
        _slots = slots;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning,';
    if (h < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  void _openQuickActions() {
    final r = _report;
    showModalBottomSheet(
      context: context,
      backgroundColor: AcadColors.cardLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Actions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            if (r != null && r.subjects.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleIconBtn(
                  icon: Icons.calculate_outlined,
                  fillColor: AcadColors.lime,
                  iconColor: AcadColors.obsidian,
                ),
                title: const Text('What-If Attendance Simulator',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text(
                    'Project attendance if you attend or miss upcoming classes'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentSubjectDetailScreen(
                        subject: r.subjects.first,
                        slots: _slots,
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.refresh_rounded),
              title: const Text('Refresh Academic Data',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Sync live attendance & marks from API'),
              onTap: () {
                Navigator.pop(ctx);
                _loadData();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.logout_rounded),
              title: const Text('Sign Out',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AcadColors.dangerText)),
              subtitle: Text(widget.api.user?.email ?? ''),
              onTap: () {
                Navigator.pop(ctx);
                widget.api.logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkTab = _tabIndex == 2;
    return Scaffold(
      backgroundColor:
          isDarkTab ? AcadColors.darkCanvas : AcadColors.canvasLight,
      extendBody: true,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AcadColors.obsidian),
            )
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _loadData)
              : IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildTodayTab(),
                    _buildScheduleTab(),
                    StudentInsightsScreen(
                      report: _report!,
                      term: _term,
                      onBack: () => setState(() => _tabIndex = 0),
                    ),
                    _buildProfileTab(),
                  ],
                ),
      bottomNavigationBar: FloatingPillNavBar(
        currentIndex: _tabIndex,
        onSelectTab: (i) => setState(() => _tabIndex = i),
        onCenterPlusTap: _openQuickActions,
        tabs: const [
          NavTabItem(label: 'Today', icon: Icons.home_filled),
          NavTabItem(label: 'Schedule', icon: Icons.calendar_today_rounded),
          NavTabItem(label: 'Insights', icon: Icons.bar_chart_rounded),
          NavTabItem(label: 'Profile', icon: Icons.person_outline_rounded),
        ],
      ),
    );
  }

  Widget _buildTodayTab() {
    final r = _report!;
    final theorySubjects =
        r.subjects.where((s) => s.subjectType == 'theory').toList();
    final labSubjects =
        r.subjects.where((s) => s.subjectType == 'lab').toList();
    double avgPct(List<StudentSubjectReport> list) => list.isEmpty
        ? 0
        : list.map((s) => s.attendancePct).reduce((a, b) => a + b) /
            list.length;

    final allMarks = r.subjects
        .expand((s) => [s.it1, s.it2, s.it3].whereType<double>())
        .toList();
    final avgIt = allMarks.isEmpty
        ? 0.0
        : allMarks.reduce((a, b) => a + b) / allMarks.length;

    final selectedDow = _selectedDate.weekday; // 1=Mon..7=Sun
    final daySlots = _slots
        .where((s) => s.dayOfWeek == selectedDow)
        .toList()
      ..sort((a, b) => a.periodNo.compareTo(b.periodNo));

    final shortage = r.subjects.where((s) => !s.isEligible).toList();
    final coachMsg = shortage.isNotEmpty
        ? '${shortage.first.subjectCode} is at ${shortage.first.attendancePct.toStringAsFixed(1)}%. Attend the next sessions to recover above ${r.threshold.toInt()}%.'
        : 'All ${r.subjects.length} subjects meet the ${r.threshold.toInt()}% university threshold. Tap to inspect subject breakdown.';

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AcadColors.obsidian,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            GreetingHeader(
              greeting: _greeting(),
              name: r.student.fullName,
              roleBadge: r.student.rollNo,
              limeIcon: Icons.bolt_rounded,
              onLimeTap: () => setState(() => _tabIndex = 2),
              menuIcon: Icons.refresh_rounded,
              onMenuTap: _loadData,
            ),
            const SizedBox(height: 16),
            DayStripCalendar(
              selectedDate: _selectedDate,
              onSelectDate: (d) => setState(() => _selectedDate = d),
            ),
            const SizedBox(height: 16),
            HeroLimeCard(
              overline: 'Attendance Overall',
              badgeText: r.shortageSubjectsCount == 0
                  ? 'All Eligible'
                  : '${r.shortageSubjectsCount} Below ${r.threshold.toInt()}%',
              badgeIcon: r.shortageSubjectsCount == 0
                  ? Icons.verified_rounded
                  : Icons.warning_amber_rounded,
              primaryValue: '${r.overallAttendancePct.toStringAsFixed(1)}%',
              primaryUnit: 'present',
              secondaryCaption: 'of ${r.threshold.toInt()}% goal',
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
            Row(
              children: [
                Expanded(
                  child: CompactStatCard(
                    label: 'Theory',
                    value: '${avgPct(theorySubjects).toStringAsFixed(0)}%',
                    target: '/100%',
                    progress: avgPct(theorySubjects) / 100,
                    barColor: AcadColors.dotLime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Labs',
                    value: '${avgPct(labSubjects).toStringAsFixed(0)}%',
                    target: '/100%',
                    progress: avgPct(labSubjects) / 100,
                    barColor: AcadColors.dotTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'IT Avg',
                    value: avgIt.toStringAsFixed(1),
                    target: '/20',
                    progress: avgIt / 20,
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
                    child: const Text(
                      'See plan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AcadColors.inkMuted,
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
                        color: AcadColors.cardLight,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.borderLight),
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
                                bgColor: AcadColors.cardSoft,
                              ),
                              Text(
                                slot.room,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AcadColors.inkMuted,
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
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AcadColors.inkMuted,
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
    final grouped = <int, List<TimetableSlot>>{};
    for (final s in _slots) {
      grouped.putIfAbsent(s.dayOfWeek, () => []).add(s);
    }
    const dayNames = {
      1: 'Monday',
      2: 'Tuesday',
      3: 'Wednesday',
      4: 'Thursday',
      5: 'Friday',
      6: 'Saturday',
    };

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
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
                    style: const TextStyle(
                        fontSize: 12.5, color: AcadColors.inkMuted),
                  ),
                ],
              ),
              CircleIconBtn(icon: Icons.refresh_rounded, onTap: _loadData),
            ],
          ),
          const SizedBox(height: 18),
          if (grouped.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AcadColors.cardLight,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AcadColors.borderLight),
              ),
              child: const Text(
                'No timetable slots published for your section yet.',
                style: TextStyle(color: AcadColors.inkMuted),
              ),
            )
          else
            for (final day in [1, 2, 3, 4, 5, 6])
              if (grouped[day]?.isNotEmpty ?? false) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 6),
                  child: Text(
                    dayNames[day]!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AcadColors.inkMuted,
                    ),
                  ),
                ),
                ...grouped[day]!.map((slot) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AcadColors.cardLight,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AcadColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: AcadColors.obsidian,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'P${slot.periodNo}',
                                  style: const TextStyle(
                                    color: AcadColors.lime,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  slot.startTime,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    PillBadge(
                                      text: slot.subjectCode,
                                      bgColor: AcadColors.limeSoft,
                                    ),
                                    const SizedBox(width: 6),
                                    if (slot.labGroupName != null)
                                      PillBadge(
                                        text: 'Lab ${slot.labGroupName}',
                                        bgColor: AcadColors.cardSoft,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  slot.subjectName,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${slot.facultyName} • Room ${slot.room} • ${slot.startTime}–${slot.endTime}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AcadColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
        ],
      ),
    );
  }

  Widget _buildProfileTab() {
    final s = _report!.student;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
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
          color: AcadColors.cardLight,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AcadColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PillBadge(
                  text: subject.subjectCode,
                  bgColor: AcadColors.cardSoft,
                ),
                const SizedBox(width: 6),
                PillBadge(
                  text: subject.subjectType == 'lab' ? 'Lab' : 'Theory',
                  bgColor: AcadColors.cardSoft,
                  textColor: AcadColors.inkMuted,
                ),
                const Spacer(),
                PillBadge(
                  text: eligible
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
                        style: const TextStyle(
                          fontSize: 12,
                          color: AcadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AcadColors.inkSubtle,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (subject.attendancePct / 100).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AcadColors.cardSoft,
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
          color: AcadColors.cardLight,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AcadColors.borderLight),
        ),
        child: Row(
          children: [
            CircleIconBtn(
              icon: icon,
              fillColor: danger ? AcadColors.dangerBg : AcadColors.cardSoft,
              iconColor: danger ? AcadColors.dangerText : AcadColors.obsidian,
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
                          danger ? AcadColors.dangerText : AcadColors.inkPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AcadColors.inkMuted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AcadColors.inkSubtle),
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
              style: const TextStyle(fontSize: 13.5, color: AcadColors.inkMuted),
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
