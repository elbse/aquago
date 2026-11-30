import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';

/// A small bar chart built from plain containers (no chart package needed).
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.highlightIndex = -1,
    this.height = 110,
  });

  final List<int> values;
  final List<String> labels;
  final int highlightIndex;
  final double height;

  @override
  Widget build(BuildContext context) {
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: height * values[i] / maxValue,
                        decoration: BoxDecoration(
                          color: i == highlightIndex
                              ? AppColors.primary
                              : const Color(0xFFBFE3F5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final label in labels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: context.tBody.copyWith(fontSize: 11),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
