import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/format.dart';

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(
    this.name, {
    super.key,
    this.size = 40,
    this.filled = false,
  });

  final String name;
  final double size;

  /// Solid blue background with white text (used on profile headers).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? AppColors.primary : AppColors.primaryLight,
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w600,
          color: filled ? Colors.white : AppColors.primaryDark,
        ),
      ),
    );
  }
}
