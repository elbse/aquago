import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

/// Horizontal row of selectable filter chips.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ChoiceChip(
          label: Text(options[i]),
          selected: i == selected,
          showCheckmark: false,
          onSelected: (_) => onChanged(i),
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          side: BorderSide(
            color: i == selected ? AppColors.primary : AppColors.border,
          ),
          labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: i == selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
