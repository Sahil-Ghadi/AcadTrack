import 'package:material_ui/material_ui.dart';

import '../../core/models/acadtrack_models.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/timetable_views.dart';

class FacultyTimetableScreen extends StatefulWidget {
  const FacultyTimetableScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<FacultyTimetableScreen> createState() => _FacultyTimetableScreenState();
}

class _FacultyTimetableScreenState extends State<FacultyTimetableScreen> {
  List<AcademicTerm> _terms = [];
  int? _termId;
  Future<List<TimetableSlot>>? _slots;
  bool _loadingTerms = true;
  String? _termError;

  @override
  void initState() {
    super.initState();
    _loadTerms();
  }

  Future<void> _loadTerms() async {
    setState(() {
      _loadingTerms = true;
      _termError = null;
    });
    try {
      final terms = await widget.api.listAcademicTerms();
      if (!mounted) return;
      _terms = terms;
      final term =
          terms.where((term) => term.isCurrent).firstOrNull ??
          terms.firstOrNull;
      if (term != null) _selectTerm(term.id);
    } catch (error) {
      if (mounted) _termError = error.toString();
    } finally {
      if (mounted) setState(() => _loadingTerms = false);
    }
  }

  void _selectTerm(int termId) {
    setState(() {
      _termId = termId;
      _slots = widget.api.listTimetableSlots(termId: termId);
    });
  }

  Widget _error(String message, VoidCallback retry) => Column(
    children: [
      Text(message, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: retry, child: const Text('Retry')),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().weekday;
    return Scaffold(
      backgroundColor: AcadColors.bg(context),
      appBar: AppBar(
        title: const Text('My Timetable'),
        actions: const [DarkModeToggleBtn(), SizedBox(width: 16)],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            if (_loadingTerms)
              const Center(child: CircularProgressIndicator())
            else if (_termError != null)
              _error(_termError!, _loadTerms)
            else if (_terms.isEmpty)
              const Center(child: Text('No academic terms available.'))
            else ...[
              DropdownButtonFormField<int>(
                initialValue: _termId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Academic term'),
                items: [
                  for (final term in _terms)
                    DropdownMenuItem(
                      value: term.id,
                      child: Text(
                        '${term.label}${term.isCurrent ? ' · Current' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id != null && id != _termId) _selectTerm(id);
                },
              ),
              const SizedBox(height: 16),
              FutureBuilder(
                future: _slots,
                builder: (context, snapshot) {
                  final loading =
                      snapshot.connectionState != ConnectionState.done;
                  return Visibility(
                    visible: !loading && !snapshot.hasError,
                    maintainState: true,
                    replacement: loading
                        ? const Center(child: CircularProgressIndicator())
                        : _error(
                            snapshot.error.toString(),
                            () => _selectTerm(_termId!),
                          ),
                    child: StructuredTimetableView(
                      slots: snapshot.data ?? const [],
                      initialDayOfWeek: today == DateTime.sunday
                          ? DateTime.monday
                          : today,
                      showAcademicContext: true,
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
