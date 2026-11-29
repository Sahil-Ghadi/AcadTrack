import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class DeptAdminShell extends StatefulWidget {
  final ApiClient api;
  const DeptAdminShell({super.key, required this.api});

  @override
  State<DeptAdminShell> createState() => _DeptAdminShellState();
}

class _DeptAdminShellState extends State<DeptAdminShell> {
  int _tabIndex = 0; // 0: Timetable, 1: Curriculum, 2: Insights, 3: Tools
  DateTime _selectedDate = DateTime.now();
  int _curriculumMode = 0; // 0: Subjects, 1: Allocations
  int? _sectionFilterId;

  AcademicTerm? _term;
  List<TimetableSlot> _slots = [];
  List<SubjectItem> _subjects = [];
  List<SubjectAssignmentItem> _assignments = [];
  List<FacultyItem> _faculty = [];
  List<SectionItem> _sections = [];
  List<DepartmentAnalytics> _analytics = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.getCurrentTerm(),
        widget.api.listTimetableSlots(),
        widget.api.listSubjects(),
        widget.api.listSubjectAssignments(),
        widget.api.listFaculty(),
        widget.api.listSections(),
        widget.api.getDepartmentAnalytics(),
      ]);
      if (!mounted) return;
      setState(() {
        _term = results[0] as AcademicTerm?;
        _slots = results[1] as List<TimetableSlot>;
        _subjects = results[2] as List<SubjectItem>;
        _assignments = results[3] as List<SubjectAssignmentItem>;
        _faculty = results[4] as List<FacultyItem>;
        _sections = results[5] as List<SectionItem>;
        _analytics = results[6] as List<DepartmentAnalytics>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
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
              'HOD Quick Actions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(
                icon: Icons.add_alarm_rounded,
                fillColor: AcadColors.lime,
                iconColor: AcadColors.obsidian,
              ),
              title: const Text('Add Timetable Slot',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Includes live 409 room & faculty clash check'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddSlotSheet();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.book_outlined),
              title: const Text('Create Subject',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Add theory, lab, or elective subject'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddSubjectSheet();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.assignment_ind_outlined),
              title: const Text('Assign Faculty to Subject',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Link faculty, subject, section & lab group'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddAssignmentSheet();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleIconBtn(icon: Icons.download_rounded),
              title: const Text('Export Timetable CSV',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                _exportCsv();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportCsv() async {
    try {
      final csv = await widget.api.exportTimetableCsv();
      if (!mounted) return;
      await showCsvExportModal(
        context,
        title: 'Department Timetable CSV',
        csvContent: csv,
        onCopy: () {
          Clipboard.setData(ClipboardData(text: csv));
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Timetable CSV copied')),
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

  Future<void> _showAddSlotSheet() async {
    if (_assignments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a subject assignment first.')),
      );
      return;
    }
    int assignId = _assignments.first.id;
    int dow = _selectedDate.weekday.clamp(1, 6);
    int period = 1;
    final startCtrl = TextEditingController(text: '09:00');
    final endCtrl = TextEditingController(text: '10:00');
    final roomCtrl = TextEditingController(text: 'R204');
    String? err;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AcadColors.cardLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add Timetable Slot',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: assignId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Subject Assignment'),
                  items: _assignments
                      .map((a) => DropdownMenuItem(
                            value: a.id,
                            child: Text('${a.shortTag} (${a.facultyName})',
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => assignId = v ?? assignId),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: dow,
                        decoration: const InputDecoration(labelText: 'Day'),
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('Monday')),
                          DropdownMenuItem(value: 2, child: Text('Tuesday')),
                          DropdownMenuItem(value: 3, child: Text('Wednesday')),
                          DropdownMenuItem(value: 4, child: Text('Thursday')),
                          DropdownMenuItem(value: 5, child: Text('Friday')),
                          DropdownMenuItem(value: 6, child: Text('Saturday')),
                        ],
                        onChanged: (v) => setS(() => dow = v ?? dow),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: period,
                        decoration: const InputDecoration(labelText: 'Period'),
                        items: List.generate(
                          8,
                          (i) => DropdownMenuItem(
                              value: i + 1, child: Text('Period ${i + 1}')),
                        ),
                        onChanged: (v) => setS(() => period = v ?? period),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: startCtrl,
                        decoration: const InputDecoration(labelText: 'Start (HH:MM)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: endCtrl,
                        decoration: const InputDecoration(labelText: 'End (HH:MM)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: roomCtrl,
                  decoration: const InputDecoration(labelText: 'Room'),
                ),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AcadColors.dangerBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      err!,
                      style: const TextStyle(
                          color: AcadColors.dangerText,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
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
                              await widget.api.createTimetableSlot(
                                subjectAssignmentId: assignId,
                                dayOfWeek: dow,
                                periodNo: period,
                                startTime: startCtrl.text.trim(),
                                endTime: endCtrl.text.trim(),
                                room: roomCtrl.text.trim(),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              _loadAll();
                            } catch (e) {
                              setS(() => err = e.toString());
                            } finally {
                              setS(() => saving = false);
                            }
                          },
                    child: Text(saving ? 'Checking clashes...' : 'Schedule Slot'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddSubjectSheet() async {
    final deptId = widget.api.user?.departmentId ??
        (_analytics.isNotEmpty ? _analytics.first.departmentId : 1);
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String type = 'theory';
    int semester = 5;
    bool isElective = false;
    bool saving = false;
    String? err;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AcadColors.cardLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Create Subject',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: 'Code (e.g. CO504)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Subject Name'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'theory', child: Text('Theory')),
                          DropdownMenuItem(value: 'lab', child: Text('Lab')),
                        ],
                        onChanged: (v) => setS(() => type = v ?? type),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: semester,
                        decoration: const InputDecoration(labelText: 'Semester'),
                        items: List.generate(
                          8,
                          (i) => DropdownMenuItem(
                              value: i + 1, child: Text('Sem ${i + 1}')),
                        ),
                        onChanged: (v) => setS(() => semester = v ?? semester),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Elective Subject'),
                  value: isElective,
                  onChanged: (v) => setS(() => isElective = v),
                ),
                if (err != null)
                  Text(err!,
                      style: const TextStyle(
                          color: AcadColors.dangerText, fontSize: 12.5)),
                const SizedBox(height: 12),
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
                              await widget.api.createSubject(
                                departmentId: deptId,
                                code: codeCtrl.text,
                                name: nameCtrl.text,
                                subjectType: type,
                                semester: semester,
                                isElective: isElective,
                                maxItMarks: 20,
                                maxAssignmentMarks: 10,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              _loadAll();
                            } catch (e) {
                              setS(() => err = e.toString());
                            } finally {
                              setS(() => saving = false);
                            }
                          },
                    child: Text(saving ? 'Saving...' : 'Create Subject'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddAssignmentSheet() async {
    if (_subjects.isEmpty || _faculty.isEmpty || _sections.isEmpty || _term == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Requires subjects, faculty, sections, and active term.')),
      );
      return;
    }
    int subId = _subjects.first.id;
    int facId = _faculty.first.id;
    int secId = _sections.first.id;
    bool saving = false;
    String? err;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AcadColors.cardLight,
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
              const Text('Assign Faculty',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: subId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: _subjects
                    .map((s) => DropdownMenuItem(
                        value: s.id, child: Text('${s.code} • ${s.name}')))
                    .toList(),
                onChanged: (v) => setS(() => subId = v ?? subId),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: facId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Faculty'),
                items: _faculty
                    .map((f) => DropdownMenuItem(
                        value: f.id, child: Text(f.fullName)))
                    .toList(),
                onChanged: (v) => setS(() => facId = v ?? facId),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: secId,
                decoration: const InputDecoration(labelText: 'Section'),
                items: _sections
                    .map((s) => DropdownMenuItem(
                        value: s.id,
                        child: Text('${s.departmentCode} Sec ${s.name}')))
                    .toList(),
                onChanged: (v) => setS(() => secId = v ?? secId),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: AcadColors.dangerText)),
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
                            await widget.api.createSubjectAssignment(
                              subjectId: subId,
                              facultyId: facId,
                              sectionId: secId,
                              termId: _term!.id,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _loadAll();
                          } catch (e) {
                            setS(() => err = e.toString());
                          } finally {
                            setS(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Assigning...' : 'Assign Subject'),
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
    final isDark = _tabIndex == 2;
    return Scaffold(
      backgroundColor: isDark ? AcadColors.darkCanvas : AcadColors.canvasLight,
      extendBody: true,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AcadColors.obsidian),
            )
          : _error != null
              ? Center(child: Text(_error!))
              : IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildTimetableTab(),
                    _buildCurriculumTab(),
                    _buildInsightsTab(),
                    _buildToolsTab(),
                  ],
                ),
      bottomNavigationBar: FloatingPillNavBar(
        currentIndex: _tabIndex,
        onSelectTab: (i) => setState(() => _tabIndex = i),
        onCenterPlusTap: _openQuickActions,
        tabs: const [
          NavTabItem(label: 'Timetable', icon: Icons.calendar_view_week_rounded),
          NavTabItem(label: 'Courses', icon: Icons.menu_book_rounded),
          NavTabItem(label: 'Insights', icon: Icons.bar_chart_rounded),
          NavTabItem(label: 'Tools', icon: Icons.tune_rounded),
        ],
      ),
    );
  }

  Widget _buildTimetableTab() {
    final dow = _selectedDate.weekday;
    final daySlots = _slots.where((s) {
      if (s.dayOfWeek != dow) return false;
      if (_sectionFilterId != null && s.sectionId != _sectionFilterId) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.periodNo.compareTo(b.periodNo));

    final deptName = _analytics.isNotEmpty
        ? _analytics.first.departmentName
        : 'Department HOD';

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            GreetingHeader(
              greeting: 'HOD Workspace,',
              name: deptName,
              roleBadge: 'HOD',
              limeIcon: Icons.add_rounded,
              onLimeTap: _showAddSlotSheet,
              menuIcon: Icons.refresh_rounded,
              onMenuTap: _loadAll,
            ),
            const SizedBox(height: 16),
            DayStripCalendar(
              selectedDate: _selectedDate,
              onSelectDate: (d) => setState(() => _selectedDate = d),
            ),
            const SizedBox(height: 16),
            HeroLimeCard(
              overline: 'Weekly Schedule',
              badgeText: _term?.label ?? 'Active Term',
              badgeIcon: Icons.calendar_month_rounded,
              primaryValue: '${_slots.length}',
              primaryUnit: 'slots',
              secondaryCaption: '${daySlots.length} on selected day',
              progress: _slots.isEmpty ? 0 : (daySlots.length / _slots.length),
              footerStats: [
                HeroFooterStat(
                    label: 'Subjects', value: '${_subjects.length}'),
                HeroFooterStat(
                    label: 'Faculty', value: '${_faculty.length}'),
                HeroFooterStat(
                    label: 'Allocations', value: '${_assignments.length}'),
              ],
            ),
            const SizedBox(height: 14),
            DarkCoachBanner(
              tag: 'Clash Guard Active',
              message:
                  'Room, faculty, and section conflicts are blocked automatically in PostgreSQL. Tap to schedule a slot.',
              icon: Icons.shield_outlined,
              onTap: _showAddSlotSheet,
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _SectionChip(
                    label: 'All Sections',
                    active: _sectionFilterId == null,
                    onTap: () => setState(() => _sectionFilterId = null),
                  ),
                  ..._sections.map((sec) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _SectionChip(
                          label: 'Sec ${sec.name}',
                          active: _sectionFilterId == sec.id,
                          onTap: () =>
                              setState(() => _sectionFilterId = sec.id),
                        ),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (daySlots.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AcadColors.cardLight,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AcadColors.borderLight),
                ),
                child: const Text(
                  'No timetable slots for this day. Select Mon–Sat or tap + to add one.',
                  style: TextStyle(color: AcadColors.inkMuted),
                ),
              )
            else
              ...daySlots.map((slot) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AcadColors.cardLight,
                      borderRadius: BorderRadius.circular(24),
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
                              Text('P${slot.periodNo}',
                                  style: const TextStyle(
                                      color: AcadColors.lime,
                                      fontWeight: FontWeight.w700)),
                              Text(slot.startTime,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 10.5)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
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
                                  PillBadge(
                                    text: 'Sec ${slot.sectionName}',
                                    bgColor: AcadColors.cardSoft,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                slot.subjectName,
                                style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${slot.facultyName} • Room ${slot.room}',
                                style: const TextStyle(
                                    fontSize: 12, color: AcadColors.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: AcadColors.dangerText, size: 20),
                          onPressed: () async {
                            await widget.api.deleteTimetableSlot(slot.id);
                            _loadAll();
                          },
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildCurriculumTab() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Curriculum',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              CircleIconBtn(
                icon: Icons.add_rounded,
                fillColor: AcadColors.lime,
                iconColor: AcadColors.obsidian,
                onTap: _curriculumMode == 0
                    ? _showAddSubjectSheet
                    : _showAddAssignmentSheet,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AcadColors.cardLight,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AcadColors.borderLight),
            ),
            child: Row(
              children: ['Subjects (${_subjects.length})', 'Allocations (${_assignments.length})']
                  .asMap()
                  .entries
                  .map((e) {
                final active = e.key == _curriculumMode;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _curriculumMode = e.key),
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
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color:
                              active ? AcadColors.lime : AcadColors.inkMuted,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          if (_curriculumMode == 0)
            ..._subjects.map((sub) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AcadColors.cardLight,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AcadColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                PillBadge(
                                    text: sub.code, bgColor: AcadColors.limeSoft),
                                const SizedBox(width: 6),
                                PillBadge(
                                  text: sub.subjectType.toUpperCase(),
                                  bgColor: AcadColors.cardSoft,
                                ),
                                if (sub.isElective) ...[
                                  const SizedBox(width: 6),
                                  const PillBadge(
                                    text: 'Elective',
                                    bgColor: AcadColors.lime,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(sub.name,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            Text(
                              'Sem ${sub.semester} • Max IT ${sub.maxItMarks.toInt()} • Assign ${sub.maxAssignmentMarks.toInt()}',
                              style: const TextStyle(
                                  fontSize: 12, color: AcadColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ))
          else
            ..._assignments.map((a) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AcadColors.cardLight,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AcadColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PillBadge(
                              text: a.subjectCode, bgColor: AcadColors.limeSoft),
                          const SizedBox(width: 6),
                          PillBadge(
                            text:
                                'Sec ${a.sectionName}${a.labGroupName != null ? ' (${a.labGroupName})' : ''}',
                            bgColor: AcadColors.cardSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(a.subjectName,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(
                        '${a.facultyName} • ${a.academicYear}',
                        style: const TextStyle(
                            fontSize: 12, color: AcadColors.inkMuted),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildInsightsTab() {
    final dept = _analytics.isNotEmpty ? _analytics.first : null;
    final total = (dept?.eligibleCount ?? 0) + (dept?.belowThresholdCount ?? 0);
    final eligiblePct =
        total == 0 ? 0.0 : ((dept?.eligibleCount ?? 0) * 100.0 / total);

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
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      'Department Insights',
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
            const SizedBox(height: 20),
            Text(
              dept?.departmentName.toUpperCase() ?? 'DEPARTMENT',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AcadColors.darkTextMuted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${(dept?.avgAttendancePct ?? 0).toStringAsFixed(1)}%',
              style: AcadTheme.displayNum(
                context,
                size: 46,
                color: AcadColors.darkTextPrimary,
              ),
            ),
            const SizedBox(height: 16),
            InteractiveDarkBarChart(
              title: 'Department Snapshot',
              subtitle: '${dept?.totalStudents ?? 0} students',
              data: [
                BarChartDatum(
                  label: 'Avg%',
                  value: dept?.avgAttendancePct ?? 0,
                  tooltipText:
                      '${(dept?.avgAttendancePct ?? 0).toStringAsFixed(0)}%',
                ),
                BarChartDatum(
                  label: 'Elig%',
                  value: eligiblePct,
                  tooltipText: '${eligiblePct.toStringAsFixed(0)}%',
                ),
                BarChartDatum(
                  label: 'Slots',
                  value: _slots.length.toDouble().clamp(0, 100),
                  tooltipText: '${_slots.length}',
                ),
                BarChartDatum(
                  label: 'Subj',
                  value: _subjects.length.toDouble().clamp(0, 100),
                  tooltipText: '${_subjects.length}',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CircularRingGauge(
                    percent: dept?.avgAttendancePct ?? 0,
                    centerText:
                        '${(dept?.avgAttendancePct ?? 0).toStringAsFixed(0)}%',
                    label: 'Attendance',
                    color: AcadColors.lime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: eligiblePct,
                    centerText: '${eligiblePct.toStringAsFixed(0)}%',
                    label: 'Eligible',
                    color: AcadColors.dotTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: 100,
                    centerText: '${dept?.totalFaculty ?? _faculty.length}',
                    label: 'Faculty',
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

  Widget _buildToolsTab() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
        children: [
          const Text('HOD Tools & Account',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          ListTile(
            tileColor: AcadColors.cardLight,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AcadColors.borderLight),
            ),
            leading: const CircleIconBtn(
              icon: Icons.event_repeat_rounded,
              fillColor: AcadColors.lime,
              iconColor: AcadColors.obsidian,
            ),
            title: const Text('Generate Lecture Sessions',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Materialize recurring sessions for a date range'),
            onTap: () async {
              final now = DateTime.now();
              final s =
                  '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
              final e =
                  '${now.year}-${now.month.toString().padLeft(2, '0')}-28';
              try {
                final count = await widget.api.generateLectureSessions(
                  startDate: s,
                  endDate: e,
                  termId: _term?.id,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Generated $count lecture session(s)')),
                  );
                }
              } catch (err) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(err.toString())));
                }
              }
            },
          ),
          const SizedBox(height: 10),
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

class _SectionChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _SectionChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? AcadColors.obsidian : AcadColors.cardLight,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? AcadColors.obsidian : AcadColors.borderLight,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? AcadColors.lime : AcadColors.inkPrimary,
          ),
        ),
      ),
    );
  }
}
