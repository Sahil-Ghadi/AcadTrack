import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../services/api_client.dart';

Future<void> offerCsvFile(
  BuildContext context,
  String filename,
  String csv,
) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(filename, style: Theme.of(sheet).textTheme.titleMedium),
          ListTile(
            leading: const Icon(Icons.download),
            title: const Text('Save CSV file'),
            onTap: () => Navigator.pop(sheet, 'save'),
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Share CSV file'),
            onTap: () => Navigator.pop(sheet, 'share'),
          ),
        ],
      ),
    ),
  );
  if (action == null) return;
  final bytes = utf8.encode(csv);
  if (action == 'share') {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'text/csv')],
        fileNameOverrides: [filename],
      ),
    );
  } else {
    final uri = await FilePicker.saveFile(
      fileName: filename,
      bytes: bytes,
      mimeType: 'text/csv',
    );
    if (uri != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('CSV file saved')));
    }
  }
}

class CsvAction extends StatelessWidget {
  const CsvAction({
    super.key,
    required this.api,
    required this.entity,
    required this.label,
    this.scope = const {},
    this.description,
    this.readOnly = false,
    this.export,
    required this.refresh,
  });
  final ApiClient api;
  final String entity, label;
  final String? description;
  final Map<String, String> scope;
  final bool readOnly;
  final Future<String> Function()? export;
  final Future<void> Function() refresh;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.table_chart_outlined),
    label: Text(label),
    onPressed: () async {
      final count = await Navigator.push<int>(
        context,
        MaterialPageRoute(builder: (_) => _CsvPage(action: this)),
      );
      if (count != null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Imported $count records')));
        await refresh();
      }
    },
  );
}

class _CsvPage extends StatefulWidget {
  const _CsvPage({required this.action});
  final CsvAction action;
  @override
  State<_CsvPage> createState() => _CsvPageState();
}

class _CsvPageState extends State<_CsvPage> {
  CsvAction get action => widget.action;
  String name = '';
  Uint8List? bytes;
  Map<String, dynamic>? preview;
  Map<String, String> mapping = {};
  bool busy = false, validated = false;
  String? error;

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> file({required bool template}) async {
    final csv = !template && action.export != null
        ? await action.export!()
        : await action.api.csvTemplate(
            action.entity,
            action.scope,
            values: !template,
          );
    final filename = [
      action.entity,
      ...action.scope.values,
      if (template) 'template',
    ].join('_');
    if (mounted) await offerCsvFile(context, '$filename.csv', csv);
  }

  Future<void> validate({bool choose = false}) async {
    if (choose) {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (files.isEmpty) return;
      final selected = files.single;
      setState(() {
        preview = null;
        validated = false;
        bytes = null;
        name = selected.name;
      });
      if ((await selected.length() ?? 0) > 5 * 1024 * 1024) {
        throw const FormatException('Choose a CSV smaller than 5 MB.');
      }
      bytes = await selected.readAsBytes();
    }
    validated = false;
    final result = await action.api.uploadCsv(
      action.entity,
      action.scope,
      name,
      bytes!,
      mapping: choose ? null : mapping,
    );
    if (!mounted) return;
    setState(() {
      preview = result;
      mapping = Map<String, String>.from(result['suggestedMappings']);
      validated = true;
    });
  }

  Future<void> confirm() async {
    final valid = preview!['validRowCount'];
    final skipped = preview!['invalidRowCount'];
    final unchanged = preview!['unchangedRowCount'] ?? 0;
    final attendance = action.entity == 'attendance';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          attendance ? 'Import and lock attendance?' : 'Confirm import?',
        ),
        content: Text(
          'Save $valid rows from $name. Skip $skipped invalid rows.${unchanged > 0 ? " Leave $unchanged blank scores unchanged." : ""}'
          '${attendance ? " This permanently locks this lecture." : ""}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result = await action.api.uploadCsv(
      action.entity,
      action.scope,
      name,
      bytes!,
      mapping: mapping,
      confirm: true,
      skipInvalid: skipped > 0,
    );
    if (mounted) Navigator.pop(context, result['importedCount'] as int);
  }

  @override
  Widget build(BuildContext context) {
    final data = preview;
    final errors = data?['errors'] as List? ?? [];
    final canSave =
        validated &&
        (data?['validRowCount'] ?? 0) > 0 &&
        !errors.any((e) => e['rowNumber'] == 0);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(action.label)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (action.description != null)
                Text(
                  action.description!,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (!action.readOnly)
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => run(() => file(template: true)),
                      child: const Text('Download template'),
                    ),
                  if (action.export != null ||
                      ['attendance', 'marks'].contains(action.entity))
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => run(() => file(template: false)),
                      child: const Text('Export CSV'),
                    ),
                  if (!action.readOnly)
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => run(() => validate(choose: true)),
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Choose CSV'),
                    ),
                ],
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (data != null) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name),
                  subtitle: Text(
                    validated
                        ? "${data['validRowCount']} valid • ${data['invalidRowCount']} invalid${(data['unchangedRowCount'] ?? 0) > 0 ? " • ${data['unchangedRowCount']} unchanged" : ""}"
                        : 'Validate the updated mapping',
                  ),
                ),
                ExpansionTile(
                  title: const Text('Column mapping'),
                  children: [
                    for (final header in data['headers'])
                      DropdownButtonFormField<String>(
                        key: ValueKey((name, header, mapping[header])),
                        initialValue: mapping[header] ?? '',
                        isExpanded: true,
                        decoration: InputDecoration(labelText: header),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Ignore'),
                          ),
                          for (final field in data['canonicalFields'])
                            DropdownMenuItem(
                              value: field['key'] as String,
                              child: Text(field['label']),
                            ),
                        ],
                        onChanged: busy
                            ? null
                            : (value) => setState(() {
                                mapping[header] = value ?? '';
                                validated = false;
                              }),
                      ),
                  ],
                ),
                if (!validated)
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            final fields = mapping.values.where(
                              (v) => v.isNotEmpty,
                            );
                            if (fields.length != fields.toSet().length) {
                              throw const FormatException(
                                'Map each field only once.',
                              );
                            }
                            await validate();
                          }),
                    child: const Text('Validate mapping'),
                  ),
                if (validated) ...[
                  for (final row in data['previewRows'])
                    ListTile(
                      title: Text("Row ${row['rowNumber']}"),
                      subtitle: Text([
                        (row['raw'] as Map).values.join(' • '),
                        if (action.entity == 'marks' && !action.scope.containsKey('component'))
                          "Calculated best two IT ${row['mapped']['best_of_two_it'] ?? '—'}"
                          " · Internal ${row['mapped']['total_internal_marks'] ?? 'Pending'}/${row['mapped']['max_internal_marks']}",
                      ].join('\n')),
                      leading: Icon(
                        row['isValid'] ? Icons.check : Icons.error_outline,
                      ),
                    ),
                  if (errors.isNotEmpty)
                    ListTile(
                      title: Text(
                        'Review ${errors.length} validation messages',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: const Text('Validation messages'),
                            ),
                            body: ListView.builder(
                              itemCount: errors.length,
                              itemBuilder: (_, i) => ListTile(
                                title: Text(
                                  errors[i]['rowNumber'] == 0
                                      ? 'Roster incomplete'
                                      : "Row ${errors[i]['rowNumber']}",
                                ),
                                subtitle: Text(errors[i]['error']),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: busy || !canSave ? null : () => run(confirm),
                    child: const Text('Review and confirm'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
