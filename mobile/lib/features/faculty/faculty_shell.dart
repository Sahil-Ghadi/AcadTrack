import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';
import 'faculty_attendance_sheet_screen.dart';
import 'faculty_marks_screen.dart';
import 'faculty_insights_screen.dart';

class FacultyShell extends StatefulWidget {
  final ApiClient api;
  const FacultyShell({super.key, required this.api});

  @override
  State<FacultyShell> createState() => _FacultyShellState();
}

class _FacultyShellState extends State<FacultyShell> {
  int _tabIndex = 0; // 0: Lectures, 1: Marks, 2: Insights, 3: Account
  DateTime _selectedDate = DateTime.now();
  AcademicTerm? _term;
  List<FacultyLecture> _lectures = [];
  List<SubjectAssignmentItem> _assignments = [];
  bool _loading = true;
  bool _loadingLectures = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  String _fmtDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.getCurrentTerm(),
        widget.api.listSubjectAssignments(),
        widget.api.getFacultyLectures(date: _fmtDate(_selectedDate)),
      ]);
      if (!mounted) return;
      setState(() {
        _term = results[0] as AcademicTerm?;
        _assignments = results[1] as List<SubjectAssignmentItem>;
        _lectures = results[2] as List<FacultyLecture>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadLecturesFor(DateTime date) async {
    setState(() {
      _selectedDate = date;
      _loadingLectures = true;
    });
    try {
      final rows = await widget.api.getFacultyLectures(date: _fmtDate(date));
      if (mounted) setState(() => _lectures = rows);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingLectures = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      _loadLecturesFor(picked);
    }
  }

  void _openQuickActions() {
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
              'Faculty Quick Actions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(
                icon: Icons.edit_calendar_rounded,
                fillColor: AcadColors.lime,
                iconColor: AcadColors.obsidian,
              ),
              title: const Text('Pick Lecture Date',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Currently viewing ${_fmtDate(_selectedDate)}'),
              onTap: () {
                Navigator.pop(ctx);
                _pickDate();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.grading_rounded),
              title: const Text('Enter Internal Marks',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('IT1, IT2, IT3 & Assignment entry'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 1);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.bar_chart_rounded),
              title: const Text('Class Statistics & CSV',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Distribution & threshold breakdown'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _tabIndex = 2);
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
    final isDark = _tabIndex == 2;
    return Scaffold(
      backgroundColor: isDark ? AcadColors.darkCanvas : AcadColors.canvasLight,
      extendBody: true,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AcadColors.obsidian),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadInitial,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildLecturesTab(),
                    FacultyMarksScreen(
                      api: widget.api,
                      assignments: _assignments,
                    ),
                    FacultyInsightsScreen(
                      api: widget.api,
                      assignments: _assignments,
                      onBack: () => setState(() => _tabIndex = 0),
                    ),
                    _buildAccountTab(),
                  ],
                ),
      bottomNavigationBar: FloatingPillNavBar(
        currentIndex: _tabIndex,
        onSelectTab: (i) => setState(() => _tabIndex = i),
        onCenterPlusTap: _openQuickActions,
        tabs: const [
          NavTabItem(label: 'Lectures', icon: Icons.co_present_rounded),
          NavTabItem(label: 'Marks', icon: Icons.grading_rounded),
          NavTabItem(label: 'Insights', icon: Icons.bar_chart_rounded),
          NavTabItem(label: 'Profile', icon: Icons.person_outline_rounded),
        ],
      ),
    );
  }

  Widget _buildLecturesTab() {
    final facultyName = _assignments.isNotEmpty
        ? _assignments.first.facultyName
        : (widget.api.user?.email.split('@').first ?? 'Faculty');
    final openLectures = _lectures
        .where((l) => !l.isLocked && l.status != 'cancelled')
        .toList();
    final lockedLectures = _lectures.where((l) => l.isLocked).toList();
    final total = _lectures.length;
    final progress = total == 0 ? 0.0 : lockedLectures.length / total;

    final coachMsg = openLectures.isNotEmpty
        ? '${openLectures.length} open lecture(s) on ${_fmtDate(_selectedDate)} pending lock. Tap ${openLectures.first.subjectCode} to mark & lock attendance.'
        : (_lectures.isEmpty
            ? 'No classes scheduled on ${_fmtDate(_selectedDate)}. Pick a weekday or demo date (e.g. Oct 5, 2026) to mark attendance.'
            : 'All ${_lectures.length} lectures on ${_fmtDate(_selectedDate)} are finalized. Switch to Marks or Insights to review.');

    return RefreshIndicator(
      onRefresh: () => _loadLecturesFor(_selectedDate),
      color: AcadColors.obsidian,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            GreetingHeader(
              greeting: 'Faculty Workspace,',
              name: facultyName,
              roleBadge: 'FACULTY',
              limeIcon: Icons.calendar_month_rounded,
              onLimeTap: _pickDate,
              menuIcon: Icons.refresh_rounded,
              onMenuTap: () => _loadLecturesFor(_selectedDate),
            ),
            const SizedBox(height: 16),
            DayStripCalendar(
              selectedDate: _selectedDate,
              onSelectDate: _loadLecturesFor,
            ),
            const SizedBox(height: 16),
            HeroLimeCard(
              overline: "Today's Lectures • ${_fmtDate(_selectedDate)}",
              badgeText: _term?.label ?? 'Active Term',
              badgeIcon: Icons.school_rounded,
              primaryValue: '${_lectures.length}',
              primaryUnit: _lectures.length == 1 ? 'session' : 'sessions',
              secondaryCaption: '${lockedLectures.length} locked & held',
              progress: progress,
              footerStats: [
                HeroFooterStat(
                    label: 'Open', value: '${openLectures.length} left'),
                HeroFooterStat(
                    label: 'Locked', value: '${lockedLectures.length} held'),
                HeroFooterStat(
                    label: 'Subjects', value: '${_assignments.length} assigned'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CompactStatCard(
                    label: 'Assigned',
                    value: '${_assignments.length}',
                    target: 'classes',
                    progress: _assignments.isEmpty ? 0 : 1,
                    barColor: AcadColors.dotLime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Open',
                    value: '${openLectures.length}',
                    target: '/${_lectures.length}',
                    progress: total == 0 ? 0 : openLectures.length / total,
                    barColor: AcadColors.dotAmber,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Locked',
                    value: '${lockedLectures.length}',
                    target: '/${_lectures.length}',
                    progress: progress,
                    barColor: AcadColors.dotTeal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DarkCoachBanner(
              tag: 'Session Advisor',
              message: coachMsg,
              icon: openLectures.isNotEmpty
                  ? Icons.fact_check_rounded
                  : Icons.event_available_rounded,
              onTap: () {
                if (openLectures.isNotEmpty) {
                  _openAttendanceSheet(openLectures.first);
                } else {
                  _pickDate();
                }
              },
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Scheduled Sessions',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                GestureDetector(
                  onTap: () => _loadLecturesFor(DateTime(2026, 10, 5)),
                  child: const PillBadge(
                    text: 'Demo: Oct 5',
                    bgColor: AcadColors.cardSoft,
                    textColor: AcadColors.inkMuted,
                    icon: Icons.bolt_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingLectures)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(color: AcadColors.obsidian),
                ),
              )
            else if (_lectures.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AcadColors.cardLight,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AcadColors.borderLight),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.event_busy_rounded,
                        size: 32, color: AcadColors.inkSubtle),
                    const SizedBox(height: 8),
                    Text(
                      'No lectures on ${_fmtDate(_selectedDate)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap another date in the calendar strip or tap Demo: Oct 5.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 12.5, color: AcadColors.inkMuted),
                    ),
                  ],
                ),
              )
            else
              ..._lectures.map((lec) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _LectureCard(
                      lecture: lec,
                      onTap: () => _openAttendanceSheet(lec),
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Future<void> _openAttendanceSheet(FacultyLecture lec) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => FacultyAttendanceSheetScreen(
          api: widget.api,
          lecture: lec,
        ),
      ),
    );
    if (changed == true) {
      _loadLecturesFor(_selectedDate);
    }
  }

  Widget _buildAccountTab() {
    final facultyName = _assignments.isNotEmpty
        ? _assignments.first.facultyName
        : 'Faculty Member';
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
        children: [
          const Text(
            'Faculty Profile',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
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
                const PillBadge(text: 'FACULTY PORTAL'),
                const SizedBox(height: 12),
                Text(
                  facultyName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.api.user?.email ?? '',
                  style: const TextStyle(
                    color: AcadColors.darkTextMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                PillBadge(
                  text: '${_assignments.length} Assigned Subjects',
                  bgColor: AcadColors.darkCardInner,
                  textColor: Colors.white,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            tileColor: AcadColors.cardLight,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AcadColors.borderLight),
            ),
            leading: const CircleIconBtn(icon: Icons.dns_outlined),
            title: const Text('Backend API URL',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(widget.api.baseUrl),
            onTap: () => showServerConfigDialog(
              context,
              currentUrl: widget.api.baseUrl,
              onSave: (u) => widget.api.setBaseUrl(u),
            ),
          ),
          const SizedBox(height: 10),
          ListTile(
            tileColor: AcadColors.cardLight,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AcadColors.borderLight),
            ),
            leading: const CircleIconBtn(
              icon: Icons.logout_rounded,
              fillColor: AcadColors.dangerBg,
              iconColor: AcadColors.dangerText,
            ),
            title: const Text('Sign Out',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AcadColors.dangerText)),
            subtitle: Text(widget.api.user?.email ?? ''),
            onTap: () => widget.api.logout(),
          ),
        ],
      ),
    );
  }
}

class _LectureCard extends StatelessWidget {
  final FacultyLecture lecture;
  final VoidCallback onTap;

  const _LectureCard({required this.lecture, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isLocked = lecture.isLocked;
    final isCancelled = lecture.status == 'cancelled';
    final statusLabel =
        isCancelled ? 'Cancelled' : (isLocked ? 'Locked & Held' : 'Open');
    final statusBg = isCancelled
        ? AcadColors.dangerBg
        : (isLocked ? AcadColors.cardSoft : AcadColors.lime);
    final statusFg = isCancelled
        ? AcadColors.dangerText
        : (isLocked ? AcadColors.inkMuted : AcadColors.obsidian);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AcadColors.cardLight,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AcadColors.borderLight),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isLocked ? AcadColors.cardSoft : AcadColors.obsidian,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    'P${lecture.periodNo}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isLocked ? AcadColors.inkMuted : AcadColors.lime,
                    ),
                  ),
                  Text(
                    lecture.startTime,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isLocked ? AcadColors.inkSubtle : Colors.white,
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
                        text: lecture.subjectCode,
                        bgColor: AcadColors.cardSoft,
                      ),
                      const SizedBox(width: 6),
                      PillBadge(
                        text: statusLabel,
                        bgColor: statusBg,
                        textColor: statusFg,
                        icon: isLocked
                            ? Icons.lock_rounded
                            : (isCancelled ? Icons.block : Icons.bolt_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    lecture.subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sec ${lecture.sectionName}${lecture.labGroupName != null ? ' (${lecture.labGroupName})' : ''} • Room ${lecture.room} • ${lecture.startTime}–${lecture.endTime}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AcadColors.inkMuted,
                    ),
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
