import '../../core/widgets/csv_workflow.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/timetable_views.dart';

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
  int? _programFilterId;
  int? _batchFilterId;
  List<AcademicTerm> _terms = [];
  List<ProgramItem> _programs = [];
  List<BatchItem> _batches = [];

  AcademicTerm? _term;
  List<TimetableSlot> _slots = [];
  List<SubjectItem> _subjects = [];
  List<SubjectAssignmentItem> _assignments = [];
  List<FacultyItem> _faculty = [];
  List<SectionItem> _sections = [];
  List<DepartmentAnalytics> _analytics = [];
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
        widget.api.listAcademicTerms(),
        widget.api.listTimetableSlots(),
        widget.api.listSubjects(),
        widget.api.listSubjectAssignments(),
        widget.api.listFaculty(),
        widget.api.listSections(),
        widget.api.getDepartmentAnalytics(),
        widget.api.listPrograms(),
        widget.api.listBatches(),
      ]);
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _hasLoaded = true;
        _terms = results[0] as List<AcademicTerm>;
        final previousTermId = _term?.id;
        _term =
            _terms.where((term) => term.id == previousTermId).firstOrNull ??
            _terms.where((term) => term.isCurrent).firstOrNull ??
            _terms.firstOrNull;
        _slots = results[1] as List<TimetableSlot>;
        _subjects = results[2] as List<SubjectItem>;
        _assignments = results[3] as List<SubjectAssignmentItem>;
        _faculty = results[4] as List<FacultyItem>;
        _sections = results[5] as List<SectionItem>;
        _analytics = results[6] as List<DepartmentAnalytics>;
        _programs = results[7] as List<ProgramItem>;
        _batches = results[8] as List<BatchItem>;
        _syncHierarchy();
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

  int _yearFor(BatchItem batch) {
    final start = int.tryParse(_term?.academicYear.split('-').first ?? '');
    return start == null ? 0 : start - batch.startYear + 1;
  }

  String _yearLabel(BatchItem batch) {
    final year = _yearFor(batch);
    if (year < 1 || year > batch.endYear - batch.startYear) {
      return '${batch.startYear}–${batch.endYear} cohort';
    }
    if (batch.programLevel == 'M.E.') return 'ME-$year';
    const engineeringYears = ['FE', 'SE', 'TE', 'BE'];
    return year <= engineeringYears.length
        ? engineeringYears[year - 1]
        : 'Year $year';
  }

  List<BatchItem> get _termBatches {
    final batches = _batches.where((batch) {
      final year = _yearFor(batch);
      return year >= 1 && year <= batch.endYear - batch.startYear;
    }).toList();
    return batches..sort((a, b) => b.startYear.compareTo(a.startYear));
  }

  List<BatchItem> get _programBatches => _termBatches
      .where((batch) => batch.programId == _programFilterId)
      .toList();

  List<SectionItem> get _batchSections =>
      _sections.where((section) => section.batchId == _batchFilterId).toList();

  void _syncHierarchy() {
    final programs = _termBatches.map((batch) => batch.programId).toSet();
    if (!programs.contains(_programFilterId)) {
      _programFilterId = _programs
          .where((p) => programs.contains(p.id))
          .firstOrNull
          ?.id;
    }
    if (!_programBatches.any((batch) => batch.id == _batchFilterId)) {
      _batchFilterId = _programBatches.firstOrNull?.id;
    }
    if (!_batchSections.any((section) => section.id == _sectionFilterId)) {
      _sectionFilterId = _batchSections.firstOrNull?.id;
    }
  }

  String _sectionLabel(SectionItem section) {
    final batch = _batches
        .where((batch) => batch.id == section.batchId)
        .firstOrNull;
    return '${batch == null ? section.startYear : _yearLabel(batch)} – Section ${section.name}';
  }

  Widget _filter(
    String label,
    int? selected,
    Iterable<(int, String)> choices,
    ValueChanged<int> onSelect,
  ) {
    final items = [
      for (final (id, text) in choices)
        DropdownMenuItem(
          value: id,
          child: Text(text, overflow: TextOverflow.ellipsis),
        ),
    ];
    return DropdownButtonFormField<int>(
      key: ValueKey((label, selected)),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: items,
      onChanged: items.isEmpty
          ? null
          : (id) {
              if (id == null) return;
              setState(() {
                onSelect(id);
                _syncHierarchy();
              });
            },
    );
  }

  Future<void> _exportCsv() async {
    try {
      final term = _term;
      final section = _sectionFilterId;
      if (term == null || section == null) {
        throw StateError('Select a timetable section first.');
      }
      final csv = await widget.api.exportTimetableCsv(
        termId: term.id,
        sectionId: section,
      );
      if (!mounted) return;
      await offerCsvFile(context, 'timetable_${term.id}_$section.csv', csv);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _showAddSlotSheet() async {
    final assignments = _assignments
        .where(
          (assignment) =>
              assignment.termId == _term?.id &&
              assignment.sectionId == _sectionFilterId,
        )
        .toList();
    if (assignments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Create a subject assignment for the selected term and section first.',
          ),
        ),
      );
      return;
    }
    int assignId = assignments.first.id;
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
      backgroundColor: AcadColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Add Timetable Slot',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: assignId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Subject Assignment',
                  ),
                  items: assignments
                      .map(
                        (a) => DropdownMenuItem(
                          value: a.id,
                          child: Text(
                            '${a.shortTag} (${a.facultyName})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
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
                            value: i + 1,
                            child: Text('Period ${i + 1}'),
                          ),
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
                        decoration: const InputDecoration(
                          labelText: 'Start (HH:MM)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: endCtrl,
                        decoration: const InputDecoration(
                          labelText: 'End (HH:MM)',
                        ),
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
                        fontSize: 12.5,
                      ),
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
                    child: Text(
                      saving ? 'Checking clashes...' : 'Schedule Slot',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAddSubjectSheet([SubjectItem? subject]) async {
    final deptId = widget.api.user?.departmentId ??
        (_analytics.isNotEmpty ? _analytics.first.departmentId : 1);
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final itCtrl = TextEditingController(text: subject?.maxItMarks.toString() ?? '20');
    final assignmentCtrl = TextEditingController(text: subject?.maxAssignmentMarks.toString() ?? '10');
    final examCtrl = TextEditingController(text: subject?.maxFinalExamMarks?.toString() ?? '');
    String type = 'theory';
    int semester = 5;
    bool isElective = false;
    bool saving = false;
    String? err;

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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject == null ? 'Create Subject' : 'Assessment maxima · ${subject.code}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (subject == null) ...[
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
                          onChanged: (value) {
                            if (value == null || value == type) return;
                            setS(() {
                              type = value;
                              if (value == 'lab' && itCtrl.text == '20' &&
                                  assignmentCtrl.text == '10') {
                                itCtrl.clear();
                                assignmentCtrl.clear();
                              }
                            });
                          },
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
                ],
                for (final (controller, label) in [
                  (itCtrl, 'IT maximum per test'),
                  (assignmentCtrl, 'Assignment maximum'),
                  (examCtrl, 'Final exam maximum (optional)'),
                ]) ...[
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: label),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  'Internal maximum = IT maximum + assignment maximum. '
                  'For standard 3-credit theory, enter 20, 10 and 45. '
                  'For a 1-credit lab, enter the approved split totalling 15 and final exam 10.',
                  style: TextStyle(color: AcadColors.textMuted(context)),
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
                              double readMax(TextEditingController controller) {
                                final value = controller.text.trim();
                                if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value) ||
                                    double.parse(value) <= 0 || double.parse(value) > 999.99) {
                                  throw const FormatException('Enter a maximum greater than zero with up to two decimals.');
                                }
                                return double.parse(value);
                              }

                              final maxIt = readMax(itCtrl);
                              final maxAssignment = readMax(assignmentCtrl);
                              if ((subject?.subjectType ?? type) == 'lab' &&
                                  (maxIt * 100).round() + (maxAssignment * 100).round() != 1500) {
                                throw const FormatException('Enter the approved lab component maxima totalling 15.');
                              }
                              final maxExam = examCtrl.text.trim().isEmpty ? null : readMax(examCtrl);
                              if (subject == null) {
                                await widget.api.createSubject(
                                  departmentId: deptId,
                                  code: codeCtrl.text,
                                  name: nameCtrl.text,
                                  subjectType: type,
                                  semester: semester,
                                  isElective: isElective,
                                  maxItMarks: maxIt,
                                  maxAssignmentMarks: maxAssignment,
                                  maxFinalExamMarks: maxExam,
                                );
                              } else {
                                await widget.api.updateAssessmentMaxima(
                                  subjectId: subject.id,
                                  maxItMarks: maxIt,
                                  maxAssignmentMarks: maxAssignment,
                                  maxFinalExamMarks: maxExam,
                                );
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              _loadAll();
                            } catch (e) {
                              setS(() => err = e.toString());
                            } finally {
                              setS(() => saving = false);
                            }
                          },
                    child: Text(saving ? 'Saving...' : subject == null ? 'Create Subject' : 'Save Maxima'),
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
    final termBatchIds = _termBatches.map((batch) => batch.id).toSet();
    final sections = _sections.where((section) => termBatchIds.contains(section.batchId)).toList();
    if (_subjects.isEmpty || _faculty.isEmpty || sections.isEmpty || _term == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Requires subjects, faculty, sections, and active term.')),
      );
      return;
    }
    int subId = _subjects.first.id;
    int facId = _faculty.first.id;
    int secId = sections.any((section) => section.id == _sectionFilterId)
        ? _sectionFilterId! : sections.first.id;
    bool saving = false;
    String? err;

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
                isExpanded: true,
                items: sections
                    .map((s) => DropdownMenuItem(
                        value: s.id,
                        child: Text('${s.programName} · ${_sectionLabel(s)}', overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) => setS(() => secId = v ?? secId),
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
                      _buildTimetableTab,
                      _buildCurriculumTab,
                      _buildInsightsTab,
                      _buildToolsTab,
                    ],
                  ),
        bottomNavigationBar: FloatingPillNavBar(
          currentIndex: _tabIndex,
          onSelectTab: (i) => setState(() => _tabIndex = i),
          tabs: const [
            NavTabItem(label: 'Timetable', icon: Icons.calendar_today_outlined),
            NavTabItem(label: 'Courses', icon: Icons.menu_book_outlined),
            NavTabItem(label: 'Insights', icon: Icons.auto_awesome_outlined),
            NavTabItem(label: 'Tools', icon: Icons.tune_rounded),
          ],
        ),
      ),
    );
  }

  Widget _buildTimetableTab() {
    final visibleSlots = _slots
        .where(
          (slot) =>
              slot.termId == _term?.id && slot.sectionId == _sectionFilterId,
        )
        .toList();
    final daySlots = visibleSlots.where(
      (slot) => slot.dayOfWeek == _selectedDate.weekday,
    );
    final programIds = _termBatches.map((batch) => batch.programId).toSet();

    final deptName = _analytics.isNotEmpty
        ? _analytics.first.departmentName
        : 'Department HOD';

    return RefreshIndicator(
      onRefresh: () async { if (!_loading) await _loadAll(); },
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            GreetingHeader(
              greeting: 'HOD Workspace,',
              name: deptName,
              roleBadge: 'HOD',
              limeIcon: Icons.add_rounded,
              onLimeTap: _showAddSlotSheet,
              menuIcon: Icons.refresh_rounded,
              onMenuTap: () { if (!_loading) _loadAll(); },
            ),
            const SizedBox(height: 16),
            _filter(
              'Academic Term',
              _term?.id,
              _terms.map((term) => (term.id, term.label)),
              (id) => _term = _terms.firstWhere((term) => term.id == id),
            ),
            const SizedBox(height: 8),
            _filter(
              'Program',
              _programFilterId,
              _programs
                  .where((p) => programIds.contains(p.id))
                  .map((p) => (p.id, '${p.level} ${p.name}')),
              (id) => _programFilterId = id,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _filter(
                    'Year',
                    _batchFilterId,
                    _programBatches.map((b) => (b.id, _yearLabel(b))),
                    (id) => _batchFilterId = id,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _filter(
                    'Section',
                    _sectionFilterId,
                    _batchSections.map((sec) => (sec.id, _sectionLabel(sec))),
                    (id) => _sectionFilterId = id,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_term != null && _sectionFilterId != null)
              CsvAction(api: widget.api, entity: 'timetable', label: 'Timetable CSV',
                description: '${_term!.label} • ${_programs.firstWhere((p) => p.id == _programFilterId).name} • ${_sectionLabel(_batchSections.firstWhere((s) => s.id == _sectionFilterId))}',
                scope: {'term_id': '${_term!.id}', 'section_id': '$_sectionFilterId'},
                export: () => widget.api.exportTimetableCsv(termId: _term!.id, sectionId: _sectionFilterId),
                refresh: _loadAll),
            DayStripCalendar(
              selectedDate: _selectedDate,
              onSelectDate: (d) => setState(() => _selectedDate = d),
            ),
            const SizedBox(height: 16),
            HeroLimeCard(
              overline: 'Weekly Schedule',
              badgeText: _term?.label ?? 'Active Term',
              badgeIcon: Icons.calendar_month_rounded,
              primaryValue: '${visibleSlots.length}',
              primaryUnit: 'slots',
              secondaryCaption: '${daySlots.length} on selected day',
              progress: visibleSlots.isEmpty
                  ? 0
                  : (daySlots.length / visibleSlots.length),
              footerStats: [
                HeroFooterStat(label: 'Subjects', value: '${_subjects.length}'),
                HeroFooterStat(label: 'Faculty', value: '${_faculty.length}'),
                HeroFooterStat(
                  label: 'Allocations',
                  value: '${_assignments.length}',
                ),
              ],
            ),
            const SizedBox(height: 14),
            DarkCoachBanner(
              tag: 'Clash Guard Active',
              message: 'Room, faculty, and section conflicts are blocked automatically in PostgreSQL. Tap to schedule a slot.',
              icon: Icons.shield_outlined,
              onTap: _showAddSlotSheet,
            ),
            const SizedBox(height: 18),
            StructuredTimetableView(
              slots: visibleSlots,
              initialDayOfWeek: _selectedDate.weekday,
              showSectionBadge: true,
              onDeleteSlot: (id) async {
                await widget.api.deleteTimetableSlot(id);
                _loadAll();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurriculumTab() {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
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
              color: AcadColors.card(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AcadColors.border(context)),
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
          if (_curriculumMode == 0)
            ..._subjects.map((sub) => Container(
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
                            Row(
                              children: [
                                PillBadge(
                                    text: sub.code, bgColor: AcadColors.limeSoft),
                                const SizedBox(width: 6),
                                PillBadge(
                                  text: sub.subjectType.toUpperCase(),
                                  bgColor: AcadColors.cardMuted(context),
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
                              'Sem ${sub.semester} • Max IT ${sub.maxItMarks} • Assign ${sub.maxAssignmentMarks}'
                              '${sub.maxFinalExamMarks == null ? '' : ' • Final ${sub.maxFinalExamMarks}'}',
                              style: TextStyle(
                                  fontSize: 12, color: AcadColors.textMuted(context)),
                            ),
                            TextButton(
                              onPressed: () => _showAddSubjectSheet(sub),
                              child: const Text('Assessment maxima'),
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
                    color: AcadColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AcadColors.border(context)),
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
                            bgColor: AcadColors.cardMuted(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(a.subjectName,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(
                        '${a.facultyName} • ${a.academicYear}',
                        style: TextStyle(
                            fontSize: 12, color: AcadColors.textMuted(context)),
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
    final pendingAttendance = dept?.attendancePending ?? true;
    final total = (dept?.eligibleCount ?? 0) + (dept?.belowThresholdCount ?? 0);
    final eligiblePct =
        total == 0 ? 0.0 : ((dept?.eligibleCount ?? 0) * 100.0 / total);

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
                      'Department Insights',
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
            const SizedBox(height: 20),
            Text(
              dept?.departmentName.toUpperCase() ?? 'DEPARTMENT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AcadColors.textMuted(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              pendingAttendance ? '—' : '${(dept?.avgAttendancePct ?? 0).toStringAsFixed(1)}%',
              style: AcadTheme.displayNum(context, size: 46),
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
                      pendingAttendance ? 'Pending' : '${(dept?.avgAttendancePct ?? 0).toStringAsFixed(0)}%',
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
                        pendingAttendance ? 'Pending' : '${(dept?.avgAttendancePct ?? 0).toStringAsFixed(0)}%',
                    label: 'Attendance',
                    color: AcadColors.lime,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CircularRingGauge(
                    percent: eligiblePct,
                    centerText: total == 0 ? '—' : '${eligiblePct.toStringAsFixed(0)}%',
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
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          const Text(
            'HOD Tools & Account',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          ListTile(
            tileColor: AcadColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: AcadColors.border(context)),
            ),
            leading: const CircleIconBtn(
              icon: Icons.event_repeat_rounded,
              fillColor: AcadColors.lime,
              iconColor: AcadColors.obsidian,
            ),
            title: const Text(
              'Generate Lecture Sessions',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Generate sessions for the selected timetable section and month',
            ),
            onTap: () async {
              try {
                final term = _term;
                final section = _sectionFilterId;
                if (term == null || section == null) {
                  throw StateError('Select a timetable section first.');
                }
                final termStart = DateTime.parse(term.startDate);
                final termEnd = DateTime.parse(term.endDate);
                final date =
                    _selectedDate.isBefore(termStart) ||
                        _selectedDate.isAfter(termEnd)
                    ? termStart
                    : _selectedDate;
                final first = DateTime(date.year, date.month);
                final last = DateTime(date.year, date.month + 1, 0);
                final count = await widget.api.generateLectureSessions(
                  startDate: (first.isBefore(termStart) ? termStart : first)
                      .toIso8601String()
                      .split('T')
                      .first,
                  endDate: (last.isAfter(termEnd) ? termEnd : last)
                      .toIso8601String()
                      .split('T')
                      .first,
                  termId: term.id,
                  sectionId: section,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Generated $count lecture session(s)'),
                    ),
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
            tileColor: AcadColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: AcadColors.border(context)),
            ),
            leading: const CircleIconBtn(icon: Icons.dns_outlined),
            title: const Text(
              'Backend API URL',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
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
            title: const Text(
              'Sign Out',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AcadColors.dangerText,
              ),
            ),
            subtitle: Text(widget.api.user?.email ?? ''),
            onTap: () => widget.api.logout(),
          ),
        ],
      ),
    );
  }
}
