import '../../core/widgets/csv_workflow.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class CollegeAdminShell extends StatefulWidget {
  final ApiClient api;
  const CollegeAdminShell({super.key, required this.api});

  @override
  State<CollegeAdminShell> createState() => _CollegeAdminShellState();
}

class _CollegeAdminShellState extends State<CollegeAdminShell> {
  int _tabIndex = 0; // 0: Overview, 1: Structure, 2: Insights, 3: Policy
  DateTime _selectedDate = DateTime.now();
  int _structureMode = 0; // 0: Depts, 1: Programs, 2: Terms

  List<DepartmentAnalytics> _analytics = [];
  List<DepartmentItem> _departments = [];
  List<ProgramItem> _programs = [];
  List<AcademicTerm> _terms = [];
  double _threshold = 75.0;
  bool _loading = true;
  bool _hasLoaded = false;
  int _loadVersion = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.getDepartmentAnalytics(),
        widget.api.listDepartments(),
        widget.api.listPrograms(),
        widget.api.listAcademicTerms(),
        widget.api.getAttendanceThreshold(),
      ]);
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _hasLoaded = true;
        _analytics = results[0] as List<DepartmentAnalytics>;
        _departments = results[1] as List<DepartmentItem>;
        _programs = results[2] as List<ProgramItem>;
        _terms = results[3] as List<AcademicTerm>;
        _threshold = results[4] as double;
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

  Future<void> _showThresholdEditor() async {
    double temp = _threshold;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      backgroundColor: AcadColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Eligibility Threshold Policy',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  PillBadge(text: '${temp.toInt()}%'),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Student eligibility recalculates immediately across the institution.',
                style: TextStyle(fontSize: 12.5, color: AcadColors.textMuted(context)),
              ),
              const SizedBox(height: 12),
              Slider(
                value: temp,
                min: 50,
                max: 95,
                divisions: 45,
                activeColor: Theme.of(context).colorScheme.primary,
                onChanged: (v) => setS(() => temp = v.roundToDouble()),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AcadColors.obsidian,
                    foregroundColor: AcadColors.lime,
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          setS(() => saving = true);
                          try {
                            final updated =
                                await widget.api.updateAttendanceThreshold(temp);
                            if (mounted) setState(() => _threshold = updated);
                            if (ctx.mounted) Navigator.pop(ctx);
                            _loadAll();
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())),
                              );
                            }
                          } finally {
                            setS(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Threshold Policy'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateDeptDialog() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AcadColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Create Department',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Department Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeCtrl,
                decoration:
                    const InputDecoration(labelText: 'Department Code (e.g. IT)'),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AcadColors.obsidian,
                    foregroundColor: AcadColors.lime,
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          setS(() {
                            saving = true;
                            err = null;
                          });
                          try {
                            await widget.api.createDepartment(
                              name: nameCtrl.text,
                              code: codeCtrl.text,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _loadAll();
                          } catch (e) {
                            setS(() => err = e.toString());
                          } finally {
                            setS(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Creating...' : 'Create Department'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), TextButton(onPressed: _loadAll, child: const Text('Retry'))]))
                : DashboardTabs(
                    index: _tabIndex,
                    builders: [
                      _buildOverviewTab,
                      _buildStructureTab,
                      _buildInsightsTab,
                      _buildPolicyTab,
                    ],
                  ),
        bottomNavigationBar: FloatingPillNavBar(
          currentIndex: _tabIndex,
          onSelectTab: (i) => setState(() => _tabIndex = i),
          tabs: const [
            NavTabItem(label: 'Today', icon: Icons.home_outlined),
            NavTabItem(label: 'Campus', icon: Icons.account_tree_outlined),
            NavTabItem(label: 'Insights', icon: Icons.auto_awesome_outlined),
            NavTabItem(label: 'Policy', icon: Icons.settings_outlined),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final totalStudents =
        _analytics.fold(0, (sum, d) => sum + d.totalStudents);
    final totalFaculty = _analytics.fold(0, (sum, d) => sum + d.totalFaculty);
    final totalEligible = _analytics.fold(0, (sum, d) => sum + d.eligibleCount);
    final totalShortage =
        _analytics.fold(0, (sum, d) => sum + d.belowThresholdCount);
    final assessed = _analytics.where((d) => !d.attendancePending).toList();
    final avgAtt = assessed.isEmpty
        ? 0.0
        : assessed.fold<double>(0, (sum,d) => sum + d.avgAttendancePct) / assessed.length;
    final currentTerms = _terms.where((t) => t.isCurrent).toList();
    final activeTerm = currentTerms.isNotEmpty ? currentTerms.first : null;

    return RefreshIndicator(
      onRefresh: () async { if (!_loading) await _loadAll(); },
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            GreetingHeader(
              greeting: 'Institution Portal,',
              name: 'College Admin',
              roleBadge: 'ADMIN',
              limeIcon: Icons.policy_outlined,
              onLimeTap: _showThresholdEditor,
              menuIcon: Icons.refresh_rounded,
              onMenuTap: () { if (!_loading) _loadAll(); },
            ),
            const SizedBox(height: 16),
            DayStripCalendar(
              selectedDate: _selectedDate,
              onSelectDate: (d) => setState(() => _selectedDate = d),
            ),
            const SizedBox(height: 16),
            HeroLimeCard(
              overline: 'Institution Attendance',
              badgeText: '${_threshold.toInt()}% Policy',
              badgeIcon: Icons.verified_user_rounded,
              primaryValue: assessed.isEmpty ? '—' : '${avgAtt.toStringAsFixed(1)}%',
              primaryUnit: 'campus avg',
              secondaryCaption: activeTerm?.label ?? 'Active Term',
              progress: avgAtt / 100.0,
              footerStats: [
                HeroFooterStat(
                    label: 'Departments', value: '${_departments.length}'),
                HeroFooterStat(label: 'Eligible', value: '$totalEligible'),
                HeroFooterStat(label: 'At Risk', value: '$totalShortage'),
              ],
              onTap: () => setState(() => _tabIndex = 2),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CompactStatCard(
                    label: 'Students',
                    value: '$totalStudents',
                    target: 'active',
                    progress: totalStudents > 0 ? 1 : 0,
                    barColor: AcadColors.dotLime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Faculty',
                    value: '$totalFaculty',
                    target: 'staff',
                    progress: totalFaculty > 0 ? 1 : 0,
                    barColor: AcadColors.dotTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CompactStatCard(
                    label: 'Threshold',
                    value: '${_threshold.toInt()}%',
                    target: 'min',
                    progress: _threshold / 100,
                    barColor: AcadColors.dotBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DarkCoachBanner(
              tag: 'Eligibility Policy',
              message:
                  'Attendance threshold is currently ${_threshold.toInt()}%. Tap to adjust campus-wide eligibility policy.',
              icon: Icons.tune_rounded,
              onTap: _showThresholdEditor,
            ),
            const SizedBox(height: 20),
            const Text(
              'Department Performance',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ..._analytics.map((d) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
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
                              text: d.departmentCode,
                              bgColor: AcadColors.limeSoft),
                          const Spacer(),
                          PillBadge(
                            text: d.attendancePending ? 'Pending' : '${d.avgAttendancePct.toStringAsFixed(1)}%',
                            bgColor: AcadColors.lime,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        d.departmentName,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${d.totalStudents} students • ${d.totalFaculty} faculty • ${d.belowThresholdCount} below ${_threshold.toInt()}%',
                        style: TextStyle(
                            fontSize: 12, color: AcadColors.textMuted(context)),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildStructureTab() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Campus Structure',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              CircleIconBtn(
                icon: Icons.add_rounded,
                fillColor: AcadColors.lime,
                iconColor: AcadColors.obsidian,
                onTap: _showCreateDeptDialog,
              ),
            ],
          ),
          Wrap(spacing: 8, children: [
            CsvAction(api: widget.api, entity: 'student', label: 'Student CSV', refresh: _loadAll),
            CsvAction(api: widget.api, entity: 'faculty', label: 'Faculty CSV', refresh: _loadAll),
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AcadColors.card(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AcadColors.border(context)),
            ),
            child: Row(
              children: ['Departments', 'Programs', 'Terms']
                  .asMap()
                  .entries
                  .map((e) {
                final active = e.key == _structureMode;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _structureMode = e.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? AcadColors.obsidian : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        e.value,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color:
                              active ? AcadColors.lime : AcadColors.textMuted(context),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          if (_structureMode == 0)
            ..._departments.map((d) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AcadColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AcadColors.border(context)),
                  ),
                  child: Row(
                    children: [
                      PillBadge(text: d.code, bgColor: AcadColors.limeSoft),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(d.name,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                      PillBadge(
                        text: d.isActive ? 'Active' : 'Inactive',
                        bgColor:
                            d.isActive ? AcadColors.lime : AcadColors.cardMuted(context),
                      ),
                    ],
                  ),
                ))
          else if (_structureMode == 1)
            ..._programs.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AcadColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AcadColors.border(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PillBadge(text: p.level, bgColor: AcadColors.limeSoft),
                          const SizedBox(width: 6),
                          PillBadge(
                            text: '${p.durationYears} yrs',
                            bgColor: AcadColors.cardMuted(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(p.name,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(p.departmentName,
                          style: TextStyle(
                              fontSize: 12, color: AcadColors.textMuted(context))),
                    ],
                  ),
                ))
          else
            ..._terms.map((t) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AcadColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AcadColors.border(context)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.label,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            Text('${t.startDate} to ${t.endDate}',
                                style: TextStyle(
                                    fontSize: 12, color: AcadColors.textMuted(context))),
                          ],
                        ),
                      ),
                      if (t.isCurrent)
                        const PillBadge(text: 'Current', bgColor: AcadColors.lime)
                      else
                        TextButton(
                          onPressed: () async {
                            await widget.api.setCurrentTerm(t.id);
                            _loadAll();
                          },
                          child: const Text('Set Active'),
                        ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildInsightsTab() {
    final assessed = _analytics.where((d) => !d.attendancePending).toList();
    final avgAtt = assessed.isEmpty
        ? 0.0
        : assessed.fold<double>(0, (sum,d) => sum + d.avgAttendancePct) / assessed.length;
    final totalElig = _analytics.fold(0, (s, d) => s + d.eligibleCount);
    final totalShort = _analytics.fold(0, (s, d) => s + d.belowThresholdCount);
    final denom = totalElig + totalShort;
    final eligRate = denom == 0 ? 0.0 : (totalElig * 100.0 / denom);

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
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      'College Insights',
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
                  icon: Icons.tune_rounded,
                  onTap: _showThresholdEditor,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'CAMPUS ATTENDANCE AVERAGE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AcadColors.textMuted(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              assessed.isEmpty ? '—' : '${avgAtt.toStringAsFixed(1)}%',
              style: AcadTheme.displayNum(context, size: 46),
            ),
            const SizedBox(height: 16),
            InteractiveDarkBarChart(
              title: 'Attendance by Department',
              subtitle: 'Target ${_threshold.toInt()}%',
              data: _analytics
                  .map((d) => BarChartDatum(
                        label: d.departmentCode,
                        value: d.avgAttendancePct,
                        tooltipText:
                            d.attendancePending ? 'Pending' : '${d.avgAttendancePct.toStringAsFixed(0)}%',
                      ))
                  .toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CircularRingGauge(
                    percent: avgAtt,
                    centerText: assessed.isEmpty ? '—' : '${avgAtt.toStringAsFixed(0)}%',
                    label: 'Campus Avg',
                    color: AcadColors.lime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: eligRate,
                    centerText: '${eligRate.toStringAsFixed(0)}%',
                    label: 'Eligible',
                    color: AcadColors.dotTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: _threshold,
                    centerText: '${_threshold.toInt()}%',
                    label: 'Policy',
                    color: AcadColors.dotBlue,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPolicyTab() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          const Text('Policy & Settings',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          ListTile(
            tileColor: AcadColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: AcadColors.border(context)),
            ),
            leading: const CircleIconBtn(
              icon: Icons.verified_user_rounded,
              fillColor: AcadColors.lime,
              iconColor: AcadColors.obsidian,
            ),
            title: const Text('Attendance Eligibility Threshold',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Minimum ${_threshold.toInt()}% required'),
            onTap: _showThresholdEditor,
          ),
          const SizedBox(height: 10),
          ListTile(
            tileColor: AcadColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: AcadColors.border(context)),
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
            tileColor: AcadColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: AcadColors.border(context)),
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
