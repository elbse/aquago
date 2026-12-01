import 'package:material_ui/material_ui.dart';

/// The AquaGo logo mark: a water drop on a rounded square.
class AquaGoMark extends StatelessWidget {
  const AquaGoMark({super.key, this.size = 48, this.onDark = false});

  final double size;

  /// Use true on a blue background (white tile, blue drop).
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
