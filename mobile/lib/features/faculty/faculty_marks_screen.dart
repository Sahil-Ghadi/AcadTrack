import '../../core/widgets/csv_workflow.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class FacultyMarksScreen extends StatefulWidget {
  final ApiClient api;
  final VoidCallback? onSaved;
  final List<SubjectAssignmentItem> assignments;

  const FacultyMarksScreen({
    super.key,
    required this.api,
    this.onSaved,
    required this.assignments,
  });

  @override
  State<FacultyMarksScreen> createState() => _FacultyMarksScreenState();
}

class _FacultyMarksScreenState extends State<FacultyMarksScreen> {
  int? _selectedAssignId;
  String _component = 'IT1';
  SubjectAssignmentItem? _meta;
  List<AssignmentMarksStudent> _students = [];
  final Map<int, TextEditingController> _controllers = {};
  int _request = 0;
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.assignments.isNotEmpty) {
      _selectedAssignId = widget.assignments.first.id;
      _loadMarks(_selectedAssignId!);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _maxForComponent() {
    if (_component == 'ASSIGNMENT') {
      return _meta?.maxAssignmentMarks ?? 10;
    }
    return _meta?.maxItMarks ?? 20;
  }

  double? _valueForComponent(AssignmentMarksStudent s) {
    switch (_component) {
      case 'IT1':
        return s.it1;
      case 'IT2':
        return s.it2;
      case 'IT3':
        return s.it3;
      case 'ASSIGNMENT':
        return s.assignment;
      default:
        return null;
    }
  }

  void _syncControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    for (final s in _students) {
      final val = _valueForComponent(s);
      final text = val == null
          ? ''
          : (val % 1 == 0 ? val.toInt().toString() : val.toString());
      _controllers[s.studentId] = TextEditingController(text: text);
    }
  }

  Future<void> _loadMarks(int assignmentId) async {
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final res = await widget.api.getAssignmentMarks(assignmentId);
      if (!mounted || request != _request) return;
      _meta = res.assignment;
      _students = res.students;
      _syncControllers();
      setState(() {});
    } catch (e) {
      if (mounted && request == _request) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _saveMarks() async {
    if (_loading || _saving || _meta == null || _meta!.id != _selectedAssignId) return;
    final maxAllowed = _maxForComponent();
    final payload = <Map<String, dynamic>>[];

    for (final s in _students) {
      final raw = _controllers[s.studentId]?.text.trim() ?? '';
      if (raw.isEmpty) continue;
      final parsed = double.tryParse(raw);
      if (parsed == null || !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw) || parsed > maxAllowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AcadColors.dangerText,
            content: Text(
              'Invalid mark for ${s.fullName}: must be between 0 and ${maxAllowed.toInt()}',
            ),
          ),
        );
        return;
      }
      payload.add({
        'student_id': s.studentId,
        'component': _component,
        'marks_obtained': parsed,
      });
    }

    if (payload.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one mark before saving.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final msg = await widget.api.submitBulkMarks(
        subjectAssignmentId: _selectedAssignId!,
        marks: payload,
      );
      if (!mounted) return;
      widget.onSaved?.call();
      await _loadMarks(_selectedAssignId!);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AcadColors.dangerText,
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatScore(double? score, double maximum) =>
      score == null ? 'Pending' : '${score.toStringAsFixed(2)}/${maximum.toStringAsFixed(maximum % 1 == 0 ? 0 : 2)}';

  @override
  Widget build(BuildContext context) {
    final hasRoster = _meta != null && _meta!.id == _selectedAssignId;
    final maxMark = _maxForComponent().toStringAsFixed(
      _maxForComponent() % 1 == 0 ? 0 : 2,
    );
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
                  Text(
                    'Internal Marks',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    'Tap a component & enter scores',
                    style: TextStyle(fontSize: 12.5, color: AcadColors.textMuted(context)),
                  ),
                ],
              ),
              if (_selectedAssignId != null)
                CircleIconBtn(
                  icon: Icons.refresh_rounded,
                  onTap: _loading || _saving ? null : () => _loadMarks(_selectedAssignId!),
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Assignment Selector Chips
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.assignments.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final a = widget.assignments[i];
                final active = a.id == _selectedAssignId;
                return GestureDetector(
                  onTap: active || _saving ? null : () {
                    setState(() => _selectedAssignId = a.id);
                    _loadMarks(a.id);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: active ? AcadColors.obsidian : AcadColors.card(context),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active
                            ? AcadColors.obsidian
                            : AcadColors.border(context),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      a.shortTag,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? AcadColors.lime : AcadColors.textPrimary(context),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Component Segmented Switcher (IT1, IT2, IT3, ASSIGNMENT)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AcadColors.card(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AcadColors.border(context)),
            ),
            child: Row(
              children: ['IT1', 'IT2', 'IT3', 'ASSIGNMENT'].map((comp) {
                final active = _component == comp;
                return Expanded(
                  child: GestureDetector(
                    onTap: active || _loading || _saving ? null : () {
                      setState(() {
                        _component = comp;
                        _syncControllers();
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: active ? AcadColors.lime : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        comp == 'ASSIGNMENT' ? 'Assign' : comp,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? AcadColors.obsidian
                              : AcadColors.textMuted(context),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          if (hasRoster)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AcadColors.limeSoft,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFD8EBA0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: AcadColors.obsidian),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${_meta!.subjectName} • Max $_component $maxMark'
                      ' • Internal /${_meta!.maxInternalMarks.toStringAsFixed(_meta!.maxInternalMarks % 1 == 0 ? 0 : 2)}'
                      '${_meta!.internalSchemePending ? ' · Awaiting approved lab assessment rule' : ''}'
                      '${_meta!.maxFinalExamMarks == null ? '' : ' • Final max ${_meta!.maxFinalExamMarks}'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AcadColors.obsidian,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),

          if (hasRoster)
            AbsorbPointer(absorbing: _loading || _saving, child: CsvAction(
              api: widget.api,
              entity: 'marks',
              label: 'Internal Marks CSV',
              description: '${_meta!.shortTag}'
                  '${_meta?.internalSchemePending == true ? '\nLab total /15 is pending approval. Leave both calculated columns blank.' : ''}'
                  '\nFill pending scores. Leave other cells blank or unchanged. '
                  'Clear the calculated columns on edited rows so AcadTrack can recompute them.',
              scope: {'assignment_id': '$_selectedAssignId'},
              refresh: () async {
                widget.onSaved?.call();
                await _loadMarks(_selectedAssignId!);
              },
            )),
          if (_loading && !hasRoster)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (!hasRoster || _students.isEmpty)
            Padding(padding: const EdgeInsets.all(20), child: Text(
              _selectedAssignId == null ? 'No assigned subjects.' :
              hasRoster ? 'No students on this roster.' : 'Could not load the roster. Tap refresh to retry.',
            ))
          else ...[
            ..._students.map((st) {
              final ctrl = _controllers[st.studentId]!;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                          Text(
                            st.fullName,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            st.rollNo,
                            style: TextStyle(
                              fontSize: 12,
                              color: AcadColors.textMuted(context),
                            ),
                          ),
                          Text(
                            'Best two IT ${_formatScore(st.bestOfTwoIt, _meta!.maxItMarks)}'
                            ' · Internal ${_formatScore(st.totalInternalMarks, _meta!.maxInternalMarks)}',
                            style: TextStyle(fontSize: 12, color: AcadColors.textMuted(context)),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 92,
                      child: TextField(
                        controller: ctrl,
                        readOnly: _loading || _saving,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: '0–$maxMark',
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _saving || _loading ? null : _saveMarks,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AcadColors.obsidian,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AcadColors.lime,
                        shape: BoxShape.circle,
                      ),
                      child: _saving
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AcadColors.obsidian,
                              ),
                            )
                          : const Icon(Icons.check_rounded,
                              color: AcadColors.obsidian),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _saving
                            ? 'Saving Marks...'
                            : 'Save All $_component Marks',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        'Max $maxMark',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AcadColors.darkTextMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
