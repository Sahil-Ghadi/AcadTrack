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
  final bool showAcademicContext;
  final ValueChanged<int>? onDeleteSlot;

  const StructuredTimetableView({
    super.key,
    required this.slots,
    this.initialDayOfWeek = 1,
    this.showSectionBadge = false,
    this.showAcademicContext = false,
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
    'Saturday',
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
    final daySlots =
        widget.slots.where((s) => s.dayOfWeek == _selectedDay).toList()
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
                const Icon(
                  Icons.event_available_rounded,
                  size: 28,
                  color: AcadColors.inkSubtle,
                ),
                const SizedBox(height: 8),
                Text(
                  'No classes on ${_dayFull[_selectedDay]}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AcadColors.textPrimary(context),
                  ),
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
              return IntrinsicHeight(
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
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: AcadColors.card(context),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isLab
                                    ? AcadColors.dotBlue.withValues(alpha: 0.35)
                                    : AcadColors.border(context),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: widget.showAcademicContext
                                  ? () => _showTimetableDetails(context, [
                                      slot,
                                    ], showAcademicContext: true)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center,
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
                                        PillBadge(
                                          text: slot.subjectCode,
                                          bgColor: isLab
                                              ? const Color(0xFFE8F0FE)
                                              : AcadColors.limeSoft,
                                          textColor: AcadColors.obsidian,
                                        ),
                                        if (widget.showSectionBadge &&
                                            !widget.showAcademicContext) ...[
                                          PillBadge(
                                            text: 'Sec ${slot.sectionName}',
                                            bgColor: AcadColors.cardMuted(
                                              context,
                                            ),
                                            textColor: AcadColors.textPrimary(
                                              context,
                                            ),
                                          ),
                                        ],
                                        if (slot.labGroupName != null &&
                                            !widget.showAcademicContext) ...[
                                          PillBadge(
                                            text: slot.labGroupName!,
                                            bgColor: AcadColors.cardMuted(
                                              context,
                                            ),
                                            textColor: AcadColors.textPrimary(
                                              context,
                                            ),
                                          ),
                                        ],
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
                                        else if (!widget.showAcademicContext)
                                          Text(
                                            slot.room,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AcadColors.textMuted(
                                                context,
                                              ),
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
                                      widget.showAcademicContext
                                          ? [
                                              ..._academicContext(slot),
                                              'Room ${slot.room}',
                                            ].join(' • ')
                                          : '${slot.facultyName} • Room ${slot.room}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AcadColors.textMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              );
            }),
          ),
      ],
    );
  }

  Widget _buildWeekGrid() => _WeekGrid(
    key: const ValueKey('grid'),
    slots: widget.slots,
    showAcademicContext: widget.showAcademicContext,
  );
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    super.key,
    required this.slots,
    required this.showAcademicContext,
  });

  final List<TimetableSlot> slots;
  final bool showAcademicContext;

  static const _headingStyle = TextStyle(
    color: AcadColors.lime,
    fontWeight: FontWeight.w700,
    fontSize: 12,
  );
  static const _tileGap = 6.0;

  static int _minutes(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  static String _clock(int time) =>
      '${(time ~/ 60).toString().padLeft(2, '0')}:${(time % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AcadColors.card(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AcadColors.border(context)),
        ),
        child: Text(
          'No timetable slots available.',
          style: TextStyle(color: AcadColors.textMuted(context)),
        ),
      );
    }
    // The college day supplies hourly guides and breaks. Actual slot edges
    // supplement those guides for schedules that use different times.
    final boundaries = <int>{
      540,
      600,
      660,
      675,
      735,
      795,
      840,
      900,
      960,
      1020,
      for (final slot in slots) ...[
        _minutes(slot.startTime),
        _minutes(slot.endTime),
      ],
    }.toList()..sort();
    final offsets = <int, double>{boundaries.first: 0};
    var width = 0.0;
    for (var i = 1; i < boundaries.length; i++) {
      width += (boundaries[i] - boundaries[i - 1]) * 1.8;
      offsets[boundaries[i]] = width;
    }

    final days = <_GridDay>[];
    final lastDay = slots.any((slot) => slot.dayOfWeek == 6) ? 6 : 5;
    final textScale = MediaQuery.textScalerOf(context);
    // Allow one subject line and two lines for the room and lab group.
    final tileHeight =
        12 + textScale.scale(11.5) * 1.4 + 2 * textScale.scale(10) * 1.4;
    for (var day = 1; day <= lastDay; day++) {
      final byTime = <(int, int), List<TimetableSlot>>{};
      for (final slot in slots.where((slot) => slot.dayOfWeek == day)) {
        byTime
            .putIfAbsent((
              _minutes(slot.startTime),
              _minutes(slot.endTime),
            ), () => [])
            .add(slot);
      }
      final intervals = byTime.keys.toList()
        ..sort(
          (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
        );
      final laneEnds = <int>[];
      final laneHeights = <double>[];
      final blocks = <_GridBlock>[];
      for (final interval in intervals) {
        final sessions = byTime[interval]!;
        final height =
            (sessions.length * tileHeight + (sessions.length + 1) * _tileGap)
                .clamp(74.0, double.infinity);
        var lane = laneEnds.indexWhere((end) => end <= interval.$1);
        if (lane < 0) {
          lane = laneEnds.length;
          laneEnds.add(interval.$2);
          laneHeights.add(height);
        } else {
          laneEnds[lane] = interval.$2;
          if (height > laneHeights[lane]) laneHeights[lane] = height;
        }
        blocks.add(_GridBlock(interval.$1, interval.$2, lane, sessions));
      }
      days.add(_GridDay(day, laneHeights.isEmpty ? [74] : laneHeights, blocks));
    }

    final headerHeight = 24 + textScale.scale(12) * 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Scroll for later periods · Tap a class for details',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AcadColors.card(context),
            border: Border.all(color: AcadColors.border(context)),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              ColoredBox(
                color: AcadColors.cardMuted(context),
                child: SizedBox(
                  width: 56,
                  child: Column(
                    children: [
                      SizedBox(
                        height: headerHeight,
                        child: const ColoredBox(
                          color: AcadColors.obsidian,
                          child: Center(
                            child: Text('Day', style: _headingStyle),
                          ),
                        ),
                      ),
                      for (final day in days)
                        SizedBox(
                          height: day.height,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(
                                  color: AcadColors.border(context),
                                ),
                                bottom: BorderSide(
                                  color: AcadColors.border(context),
                                ),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                const [
                                  'Mon',
                                  'Tue',
                                  'Wed',
                                  'Thu',
                                  'Fri',
                                  'Sat',
                                ][day.number - 1],
                                style: TextStyle(
                                  color: AcadColors.textPrimary(context),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: const PageStorageKey('week-grid-scroll'),
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: width,
                    child: Column(
                      children: [
                        SizedBox(
                          height: headerHeight,
                          child: Row(
                            children: [
                              for (var i = 1; i < boundaries.length; i++)
                                _column(
                                  context,
                                  boundaries[i - 1],
                                  boundaries[i],
                                  offsets,
                                  header: true,
                                ),
                            ],
                          ),
                        ),
                        for (final day in days)
                          SizedBox(
                            height: day.height,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (
                                        var i = 1;
                                        i < boundaries.length;
                                        i++
                                      )
                                        _column(
                                          context,
                                          boundaries[i - 1],
                                          boundaries[i],
                                          offsets,
                                        ),
                                    ],
                                  ),
                                ),
                                for (final block in day.blocks)
                                  Positioned(
                                    left: offsets[block.start]!,
                                    width:
                                        offsets[block.end]! -
                                        offsets[block.start]!,
                                    top: day.laneHeights
                                        .take(block.lane)
                                        .fold<double>(0.0, (sum, h) => sum + h),
                                    height: day.laneHeights[block.lane],
                                    child: LayoutBuilder(
                                      builder: (context, constraints) =>
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal:
                                                  (constraints.maxWidth / 8)
                                                      .clamp(0.0, 7.0),
                                              vertical: _tileGap,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                for (final (index, slot)
                                                    in block
                                                        .sessions
                                                        .indexed) ...[
                                                  if (index != 0)
                                                    const SizedBox(
                                                      height: _tileGap,
                                                    ),
                                                  SizedBox(
                                                    height: tileHeight,
                                                    child: _tile(
                                                      context,
                                                      slot,
                                                      block.sessions,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _column(
    BuildContext context,
    int start,
    int end,
    Map<int, double> offsets, {
    bool header = false,
  }) {
    final isBreak =
        (start >= 660 && end <= 675) || (start >= 795 && end <= 840);
    final width = offsets[end]! - offsets[start]!;
    final clock = '${_clock(start)}–${_clock(end)}';
    return Container(
      width: width,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: header
            ? AcadColors.obsidian
            : isBreak
            ? AcadColors.cardMuted(context)
            : null,
        border: Border(
          right: BorderSide(
            color: header ? AcadColors.darkBorder : AcadColors.border(context),
          ),
          bottom: BorderSide(
            color: header ? AcadColors.darkBorder : AcadColors.border(context),
          ),
        ),
      ),
      child: header && width >= 24
          ? Tooltip(
              message: isBreak ? 'Break · $clock' : clock,
              child: isBreak && width < 60
                  ? const Icon(
                      Icons.coffee_outlined,
                      size: 14,
                      color: AcadColors.lime,
                    )
                  : Text(
                      isBreak ? 'Lunch' : '${_clock(start)}\n${_clock(end)}',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _headingStyle,
                    ),
            )
          : null,
    );
  }

  Widget _tile(
    BuildContext context,
    TimetableSlot slot,
    List<TimetableSlot> sessions,
  ) {
    final isLab = slot.subjectType == 'lab';
    final dark = AcadColors.isDark(context);
    final fill = dark
        ? (isLab ? const Color(0xFF23364A) : const Color(0xFF313D1D))
        : (isLab ? const Color(0xFFEAF2FF) : AcadColors.limeSoft);
    final shape = BorderRadius.circular(12);
    return Material(
      color: fill,
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showTimetableDetails(
          context,
          sessions,
          showAcademicContext: showAcademicContext,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                slot.subjectCode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  fontWeight: FontWeight.w800,
                  color: dark
                      ? AcadColors.darkTextPrimary
                      : AcadColors.obsidian,
                ),
              ),
              Text(
                '${slot.room}${slot.labGroupName == null ? '' : ' • Group ${slot.labGroupName}'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: dark
                      ? (isLab
                            ? const Color(0xFFBCCFE5)
                            : const Color(0xFFCFDAB1))
                      : AcadColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<String> _academicContext(TimetableSlot slot) => [
  if (slot.programName.isNotEmpty) slot.programName,
  if (slot.cohortYearLabel.isNotEmpty) slot.cohortYearLabel,
  'Section ${slot.sectionName}',
  if (slot.labGroupName != null) 'Lab group ${slot.labGroupName}',
];

void _showTimetableDetails(
  BuildContext context,
  List<TimetableSlot> sessions, {
  required bool showAcademicContext,
}) {
  final first = sessions.first;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AcadColors.card(context),
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${first.dayName} · ${first.startTime}–${first.endTime}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final slot in sessions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${slot.subjectCode} · ${slot.subjectName}'),
              subtitle: Text(
                [
                  slot.facultyName,
                  'Room ${slot.room}',
                  if (showAcademicContext)
                    ..._academicContext(slot)
                  else ...[
                    'Section ${slot.sectionName}',
                    if (slot.labGroupName != null)
                      'Lab group ${slot.labGroupName}',
                  ],
                ].join(' · '),
              ),
            ),
        ],
      ),
    ),
  );
}

class _GridDay {
  const _GridDay(this.number, this.laneHeights, this.blocks);

  final int number;
  final List<double> laneHeights;
  final List<_GridBlock> blocks;

  double get height => laneHeights.fold(0.0, (sum, height) => sum + height);
}

class _GridBlock {
  const _GridBlock(this.start, this.end, this.lane, this.sessions);

  final int start;
  final int end;
  final int lane;
  final List<TimetableSlot> sessions;
}
