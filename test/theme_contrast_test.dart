import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/core/theme/app_colors.dart';

double contrastRatio(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('body and field colors meet WCAG AA contrast', () {
    const hintColor = AppColors.textSecondary;
    expect(
      contrastRatio(AppColors.textPrimary, AppColors.surface),
      greaterThanOrEqualTo(4.5),
      reason: 'Primary text on a field surface',
    );
    expect(
      contrastRatio(AppColors.textPrimary, AppColors.background),
      greaterThanOrEqualTo(4.5),
      reason: 'Primary text on the app background',
    );
    expect(
      contrastRatio(AppColors.textSecondary, AppColors.surface),
      greaterThanOrEqualTo(4.5),
      reason: 'Secondary text on a field surface',
    );
    expect(
      contrastRatio(AppColors.textSecondary, AppColors.background),
      greaterThanOrEqualTo(4.5),
      reason: 'Secondary text on the app background',
    );
    expect(
      contrastRatio(hintColor, AppColors.surface),
      greaterThanOrEqualTo(4.5),
      reason: 'Hint text on a field surface',
    );
    expect(
      contrastRatio(AppColors.errorText, AppColors.surface),
      greaterThanOrEqualTo(4.5),
      reason: 'Error text on a field surface',
    );
    expect(
      contrastRatio(AppColors.primaryDark, AppColors.primaryLight),
      greaterThanOrEqualTo(4.5),
      reason: 'Primary dark text on primary light',
    );
  });

  test('white text contrast on brand primary', () {
    final ratio = contrastRatio(AppColors.surface, AppColors.primary);
    debugPrint(
      'White text on AppColors.primary contrast ratio: ${ratio.toStringAsFixed(2)}:1',
    );
  });
}
