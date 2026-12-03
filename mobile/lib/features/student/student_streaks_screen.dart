import 'streak_emblem.dart';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/attendance_streaks.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class StudentStreakCard extends StatelessWidget {
  const StudentStreakCard({
    super.key,
    required this.streaks,
    required this.loading,
    required this.onTap,
  });

  final AttendanceStreaks? streaks;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final data = streaks;
    return Material(
      color: AcadColors.obsidian,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AcadColors.darkBorder),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              StreakEmblem(sessions: data?.current ?? 0, size: 58),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attendance streak',
                      style: TextStyle(
                        color: AcadColors.darkTextPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      data != null
                          ? '${data.current} in a row  ·  ${data.longest} personal best'
                          : loading
                          ? 'Loading streak…'
                          : 'View streaks and achievements',
                      style: const TextStyle(color: AcadColors.limeSoft),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AcadColors.lime),
            ],
          ),
        ),
      ),
    );
  }
}

class StudentStreaksScreen extends StatefulWidget {
  const StudentStreaksScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<StudentStreaksScreen> createState() => _StudentStreaksScreenState();
}

class _StudentStreaksScreenState extends State<StudentStreaksScreen> {
  AttendanceStreaks? _streaks;
  String? _error;
  bool _loading = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.api.getMyStreaks();
      if (mounted) setState(() => _streaks = data);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _streaks;
    return Scaffold(
      backgroundColor: AcadColors.bg(context),
      appBar: AppBar(
        title: const Text('Streaks & Achievements'),
        actions: const [DarkModeToggleBtn(), SizedBox(width: 12)],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              if (_loading && data == null)
                const Center(child: CircularProgressIndicator()),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: _load,
                    child: const Text('Retry'),
                  ),
                ),
              ],
              if (data != null) ...[
                _StreakSummary(data: data),
                const SizedBox(height: 12),
                _StreakPanel(
                  title: 'This week',
                  icon: Icons.calendar_view_week_rounded,
                  children: [
                    Row(
                      children: [
                        for (final day in data.week)
                          Expanded(child: _WeekDay(day: day)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${data.week.fold(0, (sum, day) => sum + day.present)} attended · '
                      '${data.week.fold(0, (sum, day) => sum + day.absent)} absent · '
                      '${data.week.fold(0, (sum, day) => sum + day.pending)} pending',
                      style: TextStyle(color: AcadColors.textMuted(context)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _StreakPanel(
                  title: 'Milestones',
                  icon: Icons.emoji_events_outlined,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final achievement in data.achievements)
                          Semantics(
                            label:
                                '${achievement.sessions} sessions, '
                                '${achievement.earned ? 'earned' : 'locked'}',
                            excludeSemantics: true,
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: achievement.earned
                                    ? const Color(0xFFFFDF99)
                                    : AcadColors.cardMuted(context),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: achievement.earned
                                      ? const Color(0xFFEAB658)
                                      : AcadColors.border(context),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    achievement.earned
                                        ? Icons.workspace_premium_rounded
                                        : Icons.lock_outline_rounded,
                                    size: 20,
                                    color: achievement.earned
                                        ? const Color(0xFF744615)
                                        : AcadColors.textMuted(context),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${achievement.sessions}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: achievement.earned
                                          ? AcadColors.obsidian
                                          : AcadColors.textPrimary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _MilestoneProgress(data: data),
                  ],
                ),
                const SizedBox(height: 12),
                _StreakPanel(
                  title: 'By subject',
                  children: [
                    if (data.subjects.isEmpty)
                      const Text('No subject attendance yet.'),
                    for (final subject in data.subjects)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${subject.code} · ${subject.name}'),
                        subtitle: Text(
                          '${subject.current} current · ${subject.longest} personal best',
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakSummary extends StatelessWidget {
  const _StreakSummary({required this.data});

  final AttendanceStreaks data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [Color(0xFF352D43), Color(0xFF1B1824)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Attendance streak',
                        style: TextStyle(
                          color: Color(0xFFE2D8EC),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${data.current}',
                          style: const TextStyle(
                            fontSize: 60,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -3,
                          ),
                        ),
                      ),
                      Text(
                        data.current == 1
                            ? 'session in a row'
                            : 'sessions in a row',
                      ),
                    ],
                  ),
                ),
                StreakEmblem(sessions: data.current, size: 96),
              ],
            ),
            const Divider(height: 28, color: Color(0xFF56495E)),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _stat(
                  Icons.emoji_events_outlined,
                  '${data.longest} personal best',
                ),
                _stat(
                  Icons.calendar_today_outlined,
                  '${data.daily} full teaching ${data.daily == 1 ? 'day' : 'days'} in a row',
                ),
              ],
            ),
            if (data.finalizedSessions == 0) ...[
              const SizedBox(height: 12),
              const Text('Your streak starts when attendance is finalized.'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: const Color(0xFFFFBE62), size: 16),
      const SizedBox(width: 6),
      Flexible(child: Text(label)),
    ],
  );
}

class _MilestoneProgress extends StatelessWidget {
  const _MilestoneProgress({required this.data});

  final AttendanceStreaks data;

  @override
  Widget build(BuildContext context) {
    final next = data.nextMilestone;
    if (next == null) return const Text('All milestones earned');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${data.current} of $next sessions towards your next milestone'),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: data.current / next),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          builder: (context, value, _) => ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 7,
              color: AcadColors.limeDeep,
              backgroundColor: AcadColors.cardMuted(context),
              semanticsLabel: 'Next milestone',
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final (icon, label, background, foreground) = switch (day) {
      AttendanceDay(absent: > 0) => (
        Icons.close_rounded,
        '${day.present} attended, ${day.absent} absent, ${day.pending} pending',
        AcadColors.cardMuted(context),
        AcadColors.textPrimary(context),
      ),
      AttendanceDay(pending: > 0) => (
        Icons.schedule_rounded,
        '${day.present} attended, ${day.pending} pending',
        AcadColors.cardMuted(context),
        AcadColors.textPrimary(context),
      ),
      AttendanceDay(present: > 0) => (
        Icons.check_rounded,
        'Full attendance, ${day.present} attended',
        AcadColors.lime,
        AcadColors.obsidian,
      ),
      AttendanceDay(upcoming: true) => (
        Icons.more_horiz_rounded,
        'Upcoming',
        Colors.transparent,
        AcadColors.textMuted(context),
      ),
      _ => (
        Icons.horizontal_rule_rounded,
        'No classes',
        Colors.transparent,
        AcadColors.textMuted(context),
      ),
    };
    return Tooltip(
      message: '${DateFormat.MMMEd().format(day.date)} · $label',
      child: Column(
        children: [
          Text(
            DateFormat.E().format(day.date),
            style: const TextStyle(fontSize: 11),
          ),
          const SizedBox(height: 5),
          CircleAvatar(
            radius: 14,
            backgroundColor: background,
            foregroundColor: foreground,
            child: Icon(icon, size: 16),
          ),
        ],
      ),
    );
  }
}

class _StreakPanel extends StatelessWidget {
  const _StreakPanel({required this.title, this.icon, required this.children});

  final String title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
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
              if (icon != null) ...[
                Icon(icon, color: AcadColors.limeDeep),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}
