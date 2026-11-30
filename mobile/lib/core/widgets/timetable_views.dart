import 'package:material_ui/material_ui.dart';
import '../models/acadtrack_models.dart';
import '../theme/app_theme.dart';
import 'reference_widgets.dart';

/// Structured University Timetable widget supporting both:
/// 1) Day Timeline (left time rail + period nodes + structured class blocks)
/// 2) Weekly Period x Day Matrix Grid (proper 2D timetable table)
class StructuredTimetableView extends StatefulWidget {
  final List<TimetableSlot> slots;
  final int initialDayOfWeek;
  final bool showSectionBadge;
  final ValueChanged<int>? onDeleteSlot;

  const StructuredTimetableView({
    super.key,
    required this.slots,
    this.initialDayOfWeek = 1,
    this.showSectionBadge = false,
    this.onDeleteSlot,
  });

  @override
  State<StructuredTimetableView> createState() =>
      _StructuredTimetableViewState();
}

class _StructuredTimetableViewState extends State<StructuredTimetableView> {
  int _viewMode = 0; // 0: Timeline, 1: Week Grid
  late int _selectedDay; // 1..6

  static const _dayShort = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static const _dayFull = [
    '',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday'
  ];

  @override
  void initState() {
    super.initState();
    _selectedDay = widget.initialDayOfWeek.clamp(1, 6);
  }

  @override
  void didUpdateWidget(covariant StructuredTimetableView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDayOfWeek != widget.initialDayOfWeek) {
      _selectedDay = widget.initialDayOfWeek.clamp(1, 6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AcadColors.isDark(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // View Mode Switcher: Day Timeline vs Week Grid
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AcadColors.card(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AcadColors.border(context)),
          ),
          child: Row(
            children: ['Day Timeline', 'Week Grid'].asMap().entries.map((e) {
              final active = e.key == _viewMode;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _viewMode = e.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: active
                          ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      e.value,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active
                            ? (isDark ? AcadColors.obsidian : AcadColors.lime)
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

        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          child: _viewMode == 0 ? _buildTimeline() : _buildWeekGrid(),
        ),
      ],
    );
  }

  Widget _buildTimeline() {
    final isDark = AcadColors.isDark(context);
    final daySlots = widget.slots
        .where((s) => s.dayOfWeek == _selectedDay)
        .toList()
      ..sort((a, b) => a.periodNo.compareTo(b.periodNo));

    return Column(
      key: const ValueKey('timeline'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Mon..Sat Day Selector Row
        Row(
          children: List.generate(6, (idx) {
            final day = idx + 1;
            final active = day == _selectedDay;
            final hasSlots = widget.slots.any((s) => s.dayOfWeek == day);
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedDay = day),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: active
                        ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                        : AcadColors.card(context),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: active
                          ? (isDark ? AcadColors.lime : AcadColors.obsidian)
                          : AcadColors.border(context),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _dayShort[day],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? (isDark ? AcadColors.obsidian : Colors.white)
                              : AcadColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasSlots
                              ? (active
                                  ? (isDark
                                      ? AcadColors.obsidian
                                      : AcadColors.lime)
                                  : AcadColors.dotLime)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),

        if (daySlots.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AcadColors.card(context),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AcadColors.border(context)),
            ),
            child: Column(
              children: [
                const Icon(Icons.event_available_rounded,
                    size: 28, color: AcadColors.inkSubtle),
                const SizedBox(height: 8),
                Text(
                  'No classes on ${_dayFull[_selectedDay]}',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: AcadColors.textPrimary(context)),
                ),
              ],
            ),
          )
        else
          Column(
            children: List.generate(daySlots.length, (i) {
              final slot = daySlots[i];
              final isLab = slot.subjectType == 'lab';
              final isLast = i == daySlots.length - 1;
              return FadeSlideIn(
                delayMs: i * 45,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Left Time Column
                      SizedBox(
                        width: 54,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              slot.startTime,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AcadColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              slot.endTime,
                              style: TextStyle(
                                fontSize: 11,
                                color: AcadColors.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Timeline Rail & Node
                      Column(
                        children: [
                          const SizedBox(height: 6),
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isLab
                                  ? AcadColors.dotBlue
                                  : AcadColors.lime,
                              border: Border.all(
                                color: isDark
                                    ? AcadColors.darkBorder
                                    : AcadColors.obsidian,
                                width: 2,
                              ),
                            ),
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                color: AcadColors.border(context),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      // Structured Class Block
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AcadColors.card(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isLab
                                  ? AcadColors.dotBlue.withValues(alpha: 0.35)
                                  : AcadColors.border(context),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  PillBadge(
                                    text: 'P${slot.periodNo}',
                                    bgColor: isDark
                                        ? AcadColors.lime
                                        : AcadColors.obsidian,
                                    textColor: isDark
                                        ? AcadColors.obsidian
                                        : AcadColors.lime,
                                  ),
                                  const SizedBox(width: 6),
                                  PillBadge(
                                    text: slot.subjectCode,
                                    bgColor: isLab
                                        ? const Color(0xFFE8F0FE)
                                        : AcadColors.limeSoft,
                                    textColor: AcadColors.obsidian,
                                  ),
                                  if (widget.showSectionBadge) ...[
                                    const SizedBox(width: 6),
                                    PillBadge(
                                      text: 'Sec ${slot.sectionName}',
                                      bgColor: AcadColors.cardMuted(context),
                                      textColor: AcadColors.textPrimary(context),
                                    ),
                                  ],
                                  if (slot.labGroupName != null) ...[
                                    const SizedBox(width: 6),
                                    PillBadge(
                                      text: slot.labGroupName!,
                                      bgColor: AcadColors.cardMuted(context),
                                      textColor: AcadColors.textPrimary(context),
                                    ),
                                  ],
                                  const Spacer(),
                                  if (widget.onDeleteSlot != null)
                                    GestureDetector(
                                      onTap: () =>
                                          widget.onDeleteSlot!(slot.id),
                                      child: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: AcadColors.dangerText,
                                      ),
                                    )
                                  else
                                    Text(
                                      slot.room,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AcadColors.textMuted(context),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                slot.subjectName,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AcadColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${slot.facultyName} • Room ${slot.room}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AcadColors.textMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }

  Widget _buildWeekGrid() {
    if (widget.slots.isEmpty) {
      return Container(
        key: const ValueKey('grid-empty'),
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AcadColors.cardLight,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AcadColors.borderLight),
        ),
        child: const Text(
          'No timetable slots available.',
          style: TextStyle(color: AcadColors.inkMuted),
        ),
      );
    }

    final periods = widget.slots.map((s) => s.periodNo).toSet().toList()
      ..sort();

    return Container(
      key: const ValueKey('grid'),
      decoration: BoxDecoration(
        color: AcadColors.cardLight,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AcadColors.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor:
              WidgetStateProperty.all(AcadColors.obsidian),
          headingTextStyle: const TextStyle(
            color: AcadColors.lime,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
          columnSpacing: 14,
          horizontalMargin: 14,
          dataRowMinHeight: 58,
          dataRowMaxHeight: 74,
          columns: [
            const DataColumn(label: Text('Period')),
            for (final d in [1, 2, 3, 4, 5, 6])
              DataColumn(label: Text(_dayShort[d])),
          ],
          rows: periods.map((p) {
            final sampleSlot =
                widget.slots.where((s) => s.periodNo == p).first;
            return DataRow(
              cells: [
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('P$p',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 12.5)),
                      Text(sampleSlot.startTime,
                          style: const TextStyle(
                              fontSize: 10.5, color: AcadColors.inkMuted)),
                    ],
                  ),
                ),
                for (final d in [1, 2, 3, 4, 5, 6])
                  DataCell(_buildGridCell(p, d)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildGridCell(int period, int day) {
    final matches = widget.slots
        .where((s) => s.periodNo == period && s.dayOfWeek == day)
        .toList();
    if (matches.isEmpty) {
      return const Text('—', style: TextStyle(color: AcadColors.inkSubtle));
    }
    final first = matches.first;
    final isLab = first.subjectType == 'lab';
    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isLab ? const Color(0xFFEAF2FF) : AcadColors.limeSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            matches.length > 1
                ? '${first.subjectCode} +${matches.length - 1}'
                : first.subjectCode,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              color: AcadColors.obsidian,
            ),
          ),
          Text(
            '${first.room}${first.labGroupName != null ? ' • ${first.labGroupName}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AcadColors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
