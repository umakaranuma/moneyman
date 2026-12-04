import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

class HomeHeader extends StatelessWidget {
  final DateTime selectedMonth;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool showYearOnly;
  final VoidCallback? onSearch;
  final VoidCallback? onFilter;
  final VoidCallback? onBookmark;
  final VoidCallback? onNotes;
  final VoidCallback? onClearFilters;
  final bool hasActiveFilters;
  final bool hasSearchQuery;

  const HomeHeader({
    super.key,
    required this.selectedMonth,
    required this.onPrevious,
    required this.onNext,
    this.showYearOnly = false,
    this.onSearch,
    this.onFilter,
    this.onBookmark,
    this.onNotes,
    this.onClearFilters,
    this.hasActiveFilters = false,
    this.hasSearchQuery = false,
  });

  @override
  Widget build(BuildContext context) {
    final headerText = showYearOnly
        ? '${selectedMonth.year}'
        : DateFormat('MMMM yyyy').format(selectedMonth);
    final showClear =
        (hasSearchQuery || hasActiveFilters) && onClearFilters != null;
    final size = showClear ? 30.0 : 32.0;

    final actions = <Widget>[
      if (onBookmark != null)
        AppIconButton(
          icon: Icons.bookmark_border_rounded,
          tooltip: 'Bookmarked',
          size: size,
          onTap: onBookmark!,
        ),
      if (onNotes != null)
        AppIconButton(
          icon: Icons.description_outlined,
          tooltip: 'Notes',
          size: size,
          onTap: onNotes!,
        ),
      if (onSearch != null)
        AppIconButton(
          icon: Icons.search_rounded,
          tooltip: 'Search',
          size: size,
          highlight: hasSearchQuery,
          onTap: onSearch!,
        ),
      if (onFilter != null)
        AppIconButton(
          icon: Icons.tune_rounded,
          tooltip: 'Filter',
          size: size,
          highlight: hasActiveFilters,
          onTap: onFilter!,
        ),
      if (showClear)
        AppIconButton(
          icon: Icons.filter_alt_off_rounded,
          tooltip: 'Clear filters',
          size: size,
          highlight: true,
          color: AppColors.error,
          onTap: onClearFilters!,
        ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                _ArrowButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Previous',
                  onTap: onPrevious,
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        headerText,
                        style: AppFonts.money(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          tabular: false,
                        ),
                      ),
                    ),
                  ),
                ),
                _ArrowButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Next',
                  onTap: onNext,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            actions[i],
          ],
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _ArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, size: 22, color: AppColors.textPrimary),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 30, height: 34),
    );
  }
}
