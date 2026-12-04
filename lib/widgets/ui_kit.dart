import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Flat card surface with a hairline outline. The base of every grouped block.
BoxDecoration appCardDecoration({
  double radius = AppRadius.card,
  Color? color,
  Color? borderColor,
}) {
  return BoxDecoration(
    color: color ?? AppColors.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor ?? AppColors.outline),
  );
}

/// Outlined card that keeps ink splashes inside its rounded corners.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius = AppRadius.card,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: AppColors.outline),
        ),
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// Small square outlined button used in page headers.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? color;
  final bool highlight;
  final double size;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.color,
    this.highlight = false,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.primary;
    final button = Material(
      color: highlight ? accent.withValues(alpha: 0.12) : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(
          color: highlight ? accent.withValues(alpha: 0.5) : AppColors.outline,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: 18,
            color: highlight ? accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Segmented control look for a [TabBar]: grey track with a brand-colour pill.
class AppSegmentedTabBar extends StatelessWidget {
  final TabController controller;
  final List<String> labels;
  final EdgeInsetsGeometry margin;

  const AppSegmentedTabBar({
    super.key,
    required this.controller,
    required this.labels,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(22),
      ),
      child: TabBar(
        controller: controller,
        indicator: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(19),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.28),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(19),
        labelPadding: EdgeInsets.zero,
        labelColor: AppColors.onPrimary,
        unselectedLabelColor: AppColors.textMuted,
        labelStyle: AppFonts.body(fontSize: 12, fontWeight: FontWeight.w700),
        unselectedLabelStyle: AppFonts.body(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        tabs: labels.map((label) => Tab(text: label)).toList(),
      ),
    );
  }
}

/// Rounded square that holds a category emoji or icon on a soft tint.
class AppIconTile extends StatelessWidget {
  final Widget child;
  final Color color;
  final double size;

  const AppIconTile({
    super.key,
    required this.child,
    required this.color,
    this.size = 38,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: child,
    );
  }
}

/// Grab handle shown at the top of bottom sheets.
class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 4,
      margin: const EdgeInsets.only(top: 10, bottom: 4),
      decoration: BoxDecoration(
        color: AppColors.outline,
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}

/// One line of text with the search [terms] marked.
class HighlightedText extends StatelessWidget {
  final String text;
  final List<String> terms;
  final TextStyle style;

  const HighlightedText(
    this.text, {
    super.key,
    required this.style,
    this.terms = const [],
  });

  @override
  Widget build(BuildContext context) {
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var index = 0;
    // Lower-casing can change the length of rare characters; skip highlighting
    // then rather than slice at the wrong place.
    if (terms.isNotEmpty && lower.length == text.length) {
      while (index < text.length) {
        var start = -1;
        var length = 0;
        for (final term in terms) {
          final at = lower.indexOf(term, index);
          if (at >= 0 && (start < 0 || at < start)) {
            start = at;
            length = term.length;
          }
        }
        if (start < 0) break;
        spans.add(TextSpan(text: text.substring(index, start)));
        spans.add(
          TextSpan(
            text: text.substring(start, start + length),
            style: TextStyle(
              color: AppColors.textPrimary,
              backgroundColor: AppColors.primary.withValues(alpha: 0.28),
            ),
          ),
        );
        index = start + length;
      }
    }
    spans.add(TextSpan(text: text.substring(index)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
