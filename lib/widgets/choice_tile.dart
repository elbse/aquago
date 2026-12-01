import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import 'app_card.dart';

/// A tappable card with a radio indicator (used for products and payments).
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final String? trailing;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: selected ? AppColors.primaryLight : AppColors.surface,
      borderColor: selected ? AppColors.primary : AppColors.border,
      child: Row(
        children: [
          Icon(
            selected
                ? LucideIcons.circleDot
                : LucideIcons.circle,
            color: selected ? AppColors.primary : AppColors.dotInactive,
            size: 22,
          ),
          const SizedBox(width: 12),
          if (icon != null) ...[
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tTitle),
                if (subtitle != null) Text(subtitle!, style: context.tBody),
              ],
            ),
          ),
          if (trailing != null) Text(trailing!, style: context.tTitle),
        ],
      ),
    );
  }
}
