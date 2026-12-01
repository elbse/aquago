import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../widgets/app_card.dart';
import '../../widgets/bar_chart.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/info_row.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';

class _Report {
  const _Report({
    required this.sales,
    required this.gallons,
    required this.cash,
    required this.gcash,
    required this.completed,
    required this.cancelled,
    required this.chartTitle,
    required this.values,
    required this.labels,
    required this.highlight,
  });

  final int sales;
  final int gallons;
  final int cash;
  final int gcash;
  final int completed;
  final int cancelled;
  final String chartTitle;
  final List<int> values;
  final List<String> labels;
  final int highlight;
}

// Sample report data. Replace with real queries when a backend exists.
const List<_Report> _reports = [
  _Report(
    sales: 8450,
    gallons: 312,
    cash: 5915,
    gcash: 2535,
    completed: 38,
    cancelled: 1,
    chartTitle: 'Sales today',
    values: [650, 1100, 1950, 1400, 2150, 1200],
    labels: ['8AM', '10AM', '12PM', '2PM', '4PM', '6PM'],
    highlight: 4,
  ),
  _Report(
    sales: 52300,
    gallons: 1980,
    cash: 36610,
    gcash: 15690,
    completed: 312,
    cancelled: 8,
    chartTitle: 'Sales this week',
    values: [7400, 7900, 6700, 8300, 7600, 8450, 5950],
    labels: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    highlight: 5,
  ),
  _Report(
    sales: 221400,
    gallons: 8350,
    cash: 154980,
    gcash: 66420,
    completed: 1310,
    cancelled: 29,
    chartTitle: 'Sales this month',
    values: [52100, 56800, 59000, 53500],
    labels: ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4'],
    highlight: 2,
  ),
];

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int _period = 1;

  @override
  Widget build(BuildContext context) {
    final r = _reports[_period];
    final cashShare = r.cash / r.sales;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const PageTitle('Sales and reports'),
        FilterBar(
          options: const ['Daily', 'Weekly', 'Monthly'],
          selected: _period,
          onChanged: (i) => setState(() => _period = i),
        ),
        const SizedBox(height: 16),
        StatGrid(
          cards: [
            StatCard(
              icon: LucideIcons.trendingUp,
              label: 'Total sales',
              value: peso(r.sales),
              delta: '+8%',
            ),
            StatCard(
              icon: LucideIcons.droplet,
              label: 'Gallons sold',
              value: '${r.gallons}',
            ),
          ],
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.chartTitle, style: context.tTitle),
              const SizedBox(height: 14),
              SimpleBarChart(
                values: r.values,
                labels: r.labels,
                highlightIndex: r.highlight,
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Payment methods', style: context.tTitle),
              const SizedBox(height: 12),
              InfoRow(
                'Cash',
                '${peso(r.cash)} · ${(cashShare * 100).round()}%',
              ),
              _Bar(value: cashShare, color: AppColors.primary),
              const SizedBox(height: 8),
              InfoRow(
                'GCash',
                '${peso(r.gcash)} · ${(100 - (cashShare * 100).round())}%',
              ),
              _Bar(value: 1 - cashShare, color: AppColors.primaryDark),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Order summary', style: context.tTitle),
              const SizedBox(height: 6),
              InfoRow('Completed', '${r.completed}'),
              InfoRow('Cancelled', '${r.cancelled}'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 8,
        color: color,
        backgroundColor: AppColors.primaryLight,
      ),
    );
  }
}
