import 'package:material_ui/material_ui.dart';

extension AppText on BuildContext {
  TextTheme get _t => Theme.of(this).textTheme;

  TextStyle get tTitle => _t.titleMedium!.copyWith(fontSize: 14);

  TextStyle get tBody => _t.titleMedium!.copyWith(fontSize: 13);

  TextStyle get tBig => _t.titleLarge!.copyWith(fontSize: 20);

  TextStyle get tHeading => _t.titleMedium!.copyWith(fontSize: 24);
}
