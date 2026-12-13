import 'package:flutter/material.dart';

import 'app_colors.dart';

/// One size for every screen title. The app bar theme uses it too.
TextStyle pageTitleStyle(TextTheme textTheme) => textTheme.titleLarge!.copyWith(
  fontSize: 20,
  fontWeight: FontWeight.w600,
  height: 1.3,
  color: AppColors.textPrimary,
);

extension AppText on BuildContext {
  TextTheme get _t => Theme.of(this).textTheme;

  TextStyle get tTitle => _t.titleMedium!.copyWith(fontSize: 14, height: 1.4);

  // Regular weight and grey, so titles stand out from details.
  TextStyle get tBody => _t.bodyMedium!.copyWith(
    fontSize: 13,
    height: 1.45,
    color: AppColors.textSecondary,
  );

  TextStyle get tBig => _t.titleLarge!.copyWith(fontSize: 20);

  /// Every screen title, in the app bar or at the top of a tab.
  TextStyle get tPageTitle => pageTitleStyle(_t);

  TextStyle get tHeading =>
      _t.titleLarge!.copyWith(fontSize: 24, fontWeight: FontWeight.w700);
}