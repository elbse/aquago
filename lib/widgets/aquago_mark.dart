import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The AquaGo logo mark: a water drop on a rounded square.
class AquaGoMark extends StatelessWidget {
  const AquaGoMark({super.key, this.size = 48, this.onDark = false});

  final double size;

  /// Use true on a blue background (white tile, blue drop).
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: onDark ? Colors.white : AppColors.primary,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        Icons.water_drop_rounded,
        size: size * 0.55,
        color: onDark ? AppColors.primary : Colors.white,
      ),
    );
  }
}
