import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

/// Smooth staggered fade + upward slide entrance for cards and sections.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final Duration duration;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.duration = const Duration(milliseconds: 380),
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    if (widget.delayMs == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: widget.duration,
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.04),
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Mounts each tab on first visit and retains its scroll and form state.
class DashboardTabs extends StatefulWidget {
  final int index;
  final List<Widget Function()> builders;
  const DashboardTabs({super.key, required this.index, required this.builders});

  @override
  State<DashboardTabs> createState() => _DashboardTabsState();
}

class _DashboardTabsState extends State<DashboardTabs> {
  final _pages = <int, Widget>{};

  @override
  Widget build(BuildContext context) {
    _pages[widget.index] = widget.builders[widget.index]();
    return IndexedStack(
      sizing: StackFit.expand,
      index: widget.index,
      children: [
        for (var i = 0; i < widget.builders.length; i++)
          TickerMode(
            enabled: i == widget.index,
            child: _pages[i] ?? const SizedBox.shrink(),
          ),
      ],
    );
  }
}

/// Subtle tactile spring press-down animation for cards and CTAs.
class ScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const ScaleTap({super.key, required this.child, this.onTap});

  @override
  State<ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<ScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Universal Dark/Light mode toggle button for app top bars.
class DarkModeToggleBtn extends StatelessWidget {
  final double size;
  const DarkModeToggleBtn({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final isDark = AcadColors.isDark(context);
    return CircleIconBtn(
      icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_outlined,
      size: size,
      onTap: () => AcadThemeScope.maybeOf(context)?.toggle(),
    );
  }
}

/// Circular icon button matching the reference header controls (44x44).
class CircleIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool? dark;
  final Color? fillColor;
  final Color? iconColor;
  final double size;

  const CircleIconBtn({
    super.key,
    required this.icon,
    this.onTap,
    this.dark,
    this.fillColor,
    this.iconColor,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = dark ?? AcadColors.isDark(context);
    final bg = fillColor ??
        (isDark ? AcadColors.darkCard : AcadColors.cardLight);
    final fg = iconColor ??
        (isDark ? AcadColors.darkTextPrimary : AcadColors.inkPrimary);
    final border = isDark ? AcadColors.darkBorder : AcadColors.borderLight;

    return Material(
      color: bg,
      shape: CircleBorder(
        side: fillColor != null
            ? BorderSide.none
            : BorderSide(color: border, width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 20, color: fg),
        ),
      ),
    );
  }
}

/// Top greeting bar with avatar initials, greeting subtitle, user name, lime action & settings buttons.
class GreetingHeader extends StatelessWidget {
  final String greeting;
  final String name;
  final String? roleBadge;
  final VoidCallback? onLimeTap;
  final IconData limeIcon;
  final VoidCallback? onMenuTap;
  final IconData menuIcon;

  const GreetingHeader({
    super.key,
    required this.greeting,
    required this.name,
    this.roleBadge,
    this.onLimeTap,
    this.limeIcon = Icons.auto_awesome_rounded,
    this.onMenuTap,
    this.menuIcon = Icons.tune_rounded,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'AT';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AcadColors.isDark(context);
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: isDark ? AcadColors.lime : AcadColors.obsidian,
            shape: BoxShape.circle,
            border: Border.all(color: AcadColors.border(context), width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(
            _initials,
            style: TextStyle(
              color: isDark ? AcadColors.obsidian : AcadColors.lime,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      greeting,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AcadColors.textMuted(context),
                      ),
                    ),
                  ),
                  if (roleBadge != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AcadColors.cardMuted(context),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AcadColors.border(context)),
                      ),
                      child: Text(
                        roleBadge!,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AcadColors.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 1),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: AcadColors.textPrimary(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        const DarkModeToggleBtn(size: 40),
        const SizedBox(width: 6),
        CircleIconBtn(
          icon: limeIcon,
          size: 40,
          fillColor: AcadColors.lime,
          iconColor: AcadColors.obsidian,
          onTap: onLimeTap,
        ),
        const SizedBox(width: 6),
        CircleIconBtn(
          icon: menuIcon,
          size: 40,
          onTap: onMenuTap,
        ),
      ],
    );
  }
}

/// 7-day horizontal calendar strip matching the reference ("M 23, T 24 [black pill], W 25 ...").
class DayStripCalendar extends StatelessWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;

  const DayStripCalendar({
    super.key,
    required this.selectedDate,
    required this.onSelectDate,
  });

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final monday = selectedDate.subtract(
      Duration(days: selectedDate.weekday - 1),
    );
    final days = List.generate(7, (i) => monday.add(Duration(days: i)));

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.map((day) {
        final isSelected = day.year == selectedDate.year &&
            day.month == selectedDate.month &&
            day.day == selectedDate.day;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelectDate(day),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? (AcadColors.isDark(context)
                        ? AcadColors.lime
                        : AcadColors.obsidian)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _letters[day.weekday - 1],
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? (AcadColors.isDark(context)
                              ? AcadColors.obsidian
                              : AcadColors.darkTextMuted)
                          : AcadColors.textMuted(context),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? (AcadColors.isDark(context)
                              ? AcadColors.obsidian
                              : Colors.white)
                          : AcadColors.textPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class HeroFooterStat {
  final String label;
  final String value;
  const HeroFooterStat({required this.label, required this.value});
}

/// Signature light lime-glow hero summary card from the left screen in the reference.
class HeroLimeCard extends StatelessWidget {
  final String overline;
  final String badgeText;
  final IconData badgeIcon;
  final String primaryValue;
  final String primaryUnit;
  final String secondaryCaption;
  final double progress; // 0.0 .. 1.0
  final List<HeroFooterStat> footerStats;
  final VoidCallback? onTap;

  const HeroLimeCard({
    super.key,
    required this.overline,
    required this.badgeText,
    this.badgeIcon = Icons.local_fire_department_rounded,
    required this.primaryValue,
    required this.primaryUnit,
    required this.secondaryCaption,
    required this.progress,
    required this.footerStats,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ScaleTap(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AcadColors.limeHeroStart,
              AcadColors.limeHeroMid,
              AcadColors.limeHeroEnd,
            ],
            stops: [0.0, 0.55, 1.0],
          ),
          border: Border.all(
            color: const Color(0xFFD8EBA0),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    overline.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: AcadColors.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: AcadColors.obsidian,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 13, color: AcadColors.lime),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            badgeText,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  primaryValue,
                  style: AcadTheme.displayNum(context, size: 46, color: AcadColors.inkPrimary),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          primaryUnit,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AcadColors.inkPrimary,
                          ),
                        ),
                        Text(
                          secondaryCaption,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AcadColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (context, val, _) => LinearProgressIndicator(
                  value: val,
                  minHeight: 8,
                  backgroundColor: AcadColors.obsidian.withValues(alpha: 0.12),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AcadColors.obsidian),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: footerStats.map((stat) {
                return Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stat.label,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AcadColors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stat.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AcadColors.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact white metric card matching the Protein / Carbs / Fat 3-up cards in the reference.
class CompactStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String target;
  final double progress;
  final Color barColor;

  const CompactStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.progress,
    this.barColor = AcadColors.dotLime,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AcadColors.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AcadColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AcadColors.textMuted(context),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                style: DefaultTextStyle.of(context).style,
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AcadColors.textPrimary(context),
                      letterSpacing: -0.5,
                    ),
                  ),
                  TextSpan(
                    text: ' $target',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AcadColors.textMuted(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: AcadColors.cardMuted(context),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark obsidian insight banner matching the "Nouri Coach" card in the reference.
class DarkCoachBanner extends StatelessWidget {
  final String tag;
  final String message;
  final IconData icon;
  final VoidCallback? onTap;

  const DarkCoachBanner({
    super.key,
    required this.tag,
    required this.message,
    this.icon = Icons.school_rounded,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ScaleTap(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AcadColors.obsidian,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AcadColors.lime,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 12,
                          color: AcadColors.obsidian,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          tag,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AcadColors.obsidian,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.38,
                      fontWeight: FontWeight.w500,
                      color: AcadColors.darkTextPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AcadColors.darkCardInner,
                    shape: BoxShape.circle,
                    border: Border.all(color: AcadColors.darkBorder, width: 2),
                  ),
                  child: Icon(icon, color: AcadColors.lime, size: 26),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: AcadColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.north_east_rounded,
                      size: 14,
                      color: AcadColors.obsidian,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class NavTabItem {
  final String label;
  final IconData icon;
  const NavTabItem({required this.label, required this.icon});
}

/// Floating white pill bottom bar with a dark active pill (icon + label) and clean inactive icons.
class FloatingPillNavBar extends StatelessWidget {
  final List<NavTabItem> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelectTab;

  const FloatingPillNavBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    Widget buildTab(int idx, NavTabItem item) {
      final active = idx == currentIndex;
      return Semantics(
        button: true, selected: active, label: item.label,
        onTap: active ? null : () => onSelectTab(idx),
        excludeSemantics: true,
        child: GestureDetector(
        onTap: active ? null : () => onSelectTab(idx),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: active ? 14 : 8,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: active
                ? AcadColors.lime
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.icon,
                size: 21,
                color: active
                    ? AcadColors.obsidian
                    : AcadColors.darkTextMuted,
              ),
              if (active) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AcadColors.obsidian,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ));
    }

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: AcadColors.navObsidian,
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: AcadColors.border(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < tabs.length; i++)
              Flexible(
                flex: i == currentIndex ? 3 : 1,
                child: buildTab(i, tabs[i]),
              ),
          ],
        ),
      ),
    );
  }
}

/// Interactive dark bar chart matching the "Daily calories" card on the right reference screen.
class BarChartDatum {
  final String label;
  final double value; // 0 .. max
  final String tooltipText;
  final String? detailText;

  const BarChartDatum({
    required this.label,
    required this.value,
    required this.tooltipText,
    this.detailText,
  });
}

class InteractiveDarkBarChart extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<BarChartDatum> data;
  final double maxValue;
  final double? thresholdValue;

  const InteractiveDarkBarChart({
    super.key,
    required this.title,
    required this.subtitle,
    required this.data,
    this.maxValue = 100,
    this.thresholdValue,
  });

  @override
  State<InteractiveDarkBarChart> createState() =>
      _InteractiveDarkBarChartState();
}

class _InteractiveDarkBarChartState extends State<InteractiveDarkBarChart> {
  int _selectedIdx = 0;

  @override
  void didUpdateWidget(covariant InteractiveDarkBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIdx >= widget.data.length) {
      _selectedIdx = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeMax = widget.maxValue <= 0 ? 100.0 : widget.maxValue;
    final isDark = AcadColors.isDark(context);
    final selectedDatum =
        widget.data.isNotEmpty && _selectedIdx < widget.data.length
            ? widget.data[_selectedIdx]
            : null;
    final thresholdRatio = widget.thresholdValue == null
        ? null
        : (widget.thresholdValue! / safeMax).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: AcadColors.card(context),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AcadColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AcadColors.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? AcadColors.darkCardInner : AcadColors.cardSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  widget.subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AcadColors.textMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.data.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'No chart data available',
                  style: TextStyle(color: AcadColors.textMuted(context)),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final minSlotWidth = widget.data.length <= 5 ? 64.0 : 74.0;
                final totalWidth = math.max(
                  constraints.maxWidth,
                  widget.data.length * minSlotWidth,
                );
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: totalWidth,
                    height: 184,
                    child: Stack(
                      children: [
                        if (thresholdRatio != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 26 + (120 * thresholdRatio),
                            child: IgnorePointer(
                              child: Container(
                                height: 1,
                                color: (isDark
                                        ? AcadColors.lime
                                        : AcadColors.inkSubtle)
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(widget.data.length, (i) {
                            final d = widget.data[i];
                            final selected = i == _selectedIdx;
                            final ratio = (d.value / safeMax).clamp(0.0, 1.0);
                            return Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _selectedIdx = i),
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      SizedBox(
                                        height: 26,
                                        child: Center(
                                          child: AnimatedOpacity(
                                            opacity: selected ? 1.0 : 0.0,
                                            duration: const Duration(
                                                milliseconds: 160),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? AcadColors.lime
                                                    : AcadColors.obsidian,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  d.tooltipText,
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDark
                                                        ? AcadColors.obsidian
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      SizedBox(
                                        height: 120,
                                        width: 28,
                                        child: Stack(
                                          alignment: Alignment.bottomCenter,
                                          children: [
                                            Container(
                                              width: 28,
                                              height: 120,
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? const Color(0xFF21261D)
                                                    : const Color(0xFFF0F2E8),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                            ),
                                            if (ratio > 0)
                                              TweenAnimationBuilder<double>(
                                                tween: Tween<double>(
                                                  begin: ratio,
                                                  end: ratio,
                                                ),
                                                duration: Duration(
                                                  milliseconds: 420 + i * 45,
                                                ),
                                                curve: Curves.easeOutCubic,
                                                builder: (context, animRatio,
                                                        child) =>
                                                    FractionallySizedBox(
                                                  heightFactor:
                                                      animRatio.clamp(0.08, 1.0),
                                                  child: child,
                                                ),
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 220,
                                                  ),
                                                  width: 28,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                    gradient: selected
                                                        ? const LinearGradient(
                                                            begin: Alignment
                                                                .topCenter,
                                                            end: Alignment
                                                                .bottomCenter,
                                                            colors: [
                                                              AcadColors
                                                                  .limeBright,
                                                              AcadColors
                                                                  .limeDeep,
                                                            ],
                                                          )
                                                        : null,
                                                    color: selected
                                                        ? null
                                                        : (isDark
                                                            ? const Color(
                                                                0xFF3E4537)
                                                            : const Color(
                                                                0xFFD8DFC6)),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        d.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? AcadColors.textPrimary(context)
                                              : AcadColors.textMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (selectedDatum?.detailText != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: isDark ? AcadColors.darkCardInner : AcadColors.cardSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                selectedDatum!.detailText!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AcadColors.textPrimary(context),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Circular progress ring gauge matching the 3-up rings on the dark Insights screen.
class CircularRingGauge extends StatelessWidget {
  final double percent; // 0..100
  final String centerText;
  final String label;
  final Color color;

  const CircularRingGauge({
    super.key,
    required this.percent,
    required this.centerText,
    required this.label,
    this.color = AcadColors.lime,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AcadColors.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AcadColors.card(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AcadColors.border(context)),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 66,
            height: 66,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: 0,
                end: (percent / 100.0).clamp(0.0, 1.0),
              ),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, val, child) => CustomPaint(
                painter: _RingPainter(
                  fraction: val,
                  color: color,
                  trackColor:
                      isDark ? const Color(0xFF282E22) : AcadColors.cardSoft,
                ),
                child: child,
              ),
              child: Center(
                child: Text(
                  centerText,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AcadColors.textPrimary(context),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AcadColors.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final Color trackColor;

  _RingPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.5;
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);
    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.color != color;
}

/// Sticky bottom dark pill CTA matching the middle detail screen ("♡  + Log this meal 186 kcal").
class StickyBottomActionBar extends StatelessWidget {
  final IconData leadingIcon;
  final VoidCallback? onLeadingTap;
  final String ctaLabel;
  final String? trailingStat;
  final bool loading;
  final bool disabled;
  final VoidCallback? onCtaTap;

  const StickyBottomActionBar({
    super.key,
    required this.leadingIcon,
    this.onLeadingTap,
    required this.ctaLabel,
    this.trailingStat,
    this.loading = false,
    this.disabled = false,
    this.onCtaTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Row(
          children: [
            CircleIconBtn(
              icon: leadingIcon,
              onTap: onLeadingTap,
              size: 54,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: (loading || disabled) ? null : onCtaTap,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: disabled ? 0.55 : 1.0,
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
                          child: loading
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AcadColors.obsidian,
                                  ),
                                )
                              : const Icon(
                                  Icons.add_rounded,
                                  color: AcadColors.obsidian,
                                  size: 22,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            ctaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        if (trailingStat != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Text(
                              trailingStat!,
                              style: const TextStyle(
                                color: AcadColors.darkTextMuted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PillBadge extends StatelessWidget {
  final String text;
  final Color bgColor;
  final Color? textColor;
  final IconData? icon;

  const PillBadge({
    super.key,
    required this.text,
    this.bgColor = AcadColors.lime,
    this.textColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = textColor ?? (ThemeData.estimateBrightnessForColor(bgColor) == Brightness.dark
        ? AcadColors.darkTextPrimary : AcadColors.obsidian);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog for editing the AcadTrack backend URL + quick switching accounts.
Future<void> showServerConfigDialog(
  BuildContext context, {
  required String currentUrl,
  required ValueChanged<String> onSave,
}) async {
  final controller = TextEditingController(text: currentUrl);
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AcadColors.card(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        'Backend API URL',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Use http://localhost:5000 for desktop/iOS, http://10.0.2.2:5000 for Android emulator, or your PC LAN IP for a physical phone.',
            style: TextStyle(fontSize: 12.5, color: AcadColors.textMuted(context)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'API Base URL',
              hintText: 'http://localhost:5000',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AcadColors.obsidian,
            foregroundColor: AcadColors.lime,
          ),
          onPressed: () {
            onSave(controller.text);
            Navigator.pop(ctx);
          },
          child: const Text('Save URL'),
        ),
      ],
    ),
  );
}

Future<void> showCsvExportModal(
  BuildContext context, {
  required String title,
  required String csvContent,
  required VoidCallback onCopy,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AcadColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AcadColors.lime,
                    foregroundColor: AcadColors.obsidian,
                  ),
                  onPressed: () {
                    onCopy();
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy CSV'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AcadColors.obsidian,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  child: SelectableText(
                    csvContent,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: AcadColors.darkTextPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
