import 'package:material_ui/material_ui.dart';
import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class FacultyMarksScreen extends StatefulWidget {
  final ApiClient api;
  final List<SubjectAssignmentItem> assignments;

  const FacultyMarksScreen({
    super.key,
    required this.api,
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
    setState(() => _loading = true);
    try {
      final res = await widget.api.getAssignmentMarks(assignmentId);
      if (!mounted) return;
      _meta = res.assignment;
      _students = res.students;
      _syncControllers();
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveMarks() async {
    if (_selectedAssignId == null) return;
    final maxAllowed = _maxForComponent();
    final payload = <Map<String, dynamic>>[];

    for (final s in _students) {
      final raw = _controllers[s.studentId]?.text.trim() ?? '';
      if (raw.isEmpty) continue;
      final parsed = double.tryParse(raw);
      if (parsed == null || parsed < 0 || parsed > maxAllowed) {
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

  @override
  Widget build(BuildContext context) {
    final maxMark = _maxForComponent().toInt();
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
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
                    style: TextStyle(fontSize: 12.5, color: AcadColors.inkMuted),
                  ),
                ],
              ),
              if (_selectedAssignId != null)
                CircleIconBtn(
                  icon: Icons.refresh_rounded,
                  onTap: () => _loadMarks(_selectedAssignId!),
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
                  onTap: () {
                    setState(() => _selectedAssignId = a.id);
                    _loadMarks(a.id);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: active ? AcadColors.obsidian : AcadColors.cardLight,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active
                            ? AcadColors.obsidian
                            : AcadColors.borderLight,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      a.shortTag,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? AcadColors.lime : AcadColors.inkPrimary,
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
              color: AcadColors.cardLight,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AcadColors.borderLight),
            ),
            child: Row(
              children: ['IT1', 'IT2', 'IT3', 'ASSIGNMENT'].map((comp) {
                final active = _component == comp;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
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
                              : AcadColors.inkMuted,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          if (_meta != null)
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
                      '${_meta!.subjectName} • Max $_component mark is $maxMark',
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

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(color: AcadColors.obsidian),
              ),
            )
          else ...[
            ..._students.map((st) {
              final ctrl = _controllers[st.studentId]!;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                          Text(
                            st.fullName,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            st.rollNo,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AcadColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 92,
                      child: TextField(
                        controller: ctrl,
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
              onTap: _saving ? null : _saveMarks,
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
