import 'order.dart';

/// Reporting period on the Sales and reports screen.
enum ReportPeriod { daily, weekly, monthly }

/// Sales figures for one period, computed from the station's orders.
///
/// Uses the same rules as the dashboard: a sale is a delivered order,
/// dated by its delivery time and counted at its order total.
class SalesReport {
  const SalesReport({
    required this.period,
    required this.sales,
    required this.previousSales,
    required this.gallons,
    required this.cash,
    required this.gcash,
    required this.completed,
    required this.cancelled,
    required this.values,
    required this.labels,
    required this.fullLabels,
  });

  final ReportPeriod period;
  final int sales;

  /// Sales in the period before this one (yesterday, last week, last month).
  final int previousSales;

  /// Containers delivered (refills plus new containers).
  final int gallons;
  final int cash;
  final int gcash;
  final int completed;
  final int cancelled;

  /// Sales per chart bar, with a short and a readable label for each.
  final List<int> values;
  final List<String> labels;
  final List<String> fullLabels;

  String get heading => switch (period) {
    ReportPeriod.daily => 'Total sales today',
    ReportPeriod.weekly => 'Total sales this week',
    ReportPeriod.monthly => 'Total sales this month',
  };

  String get chartTitle => switch (period) {
    ReportPeriod.daily => 'Sales today',
    ReportPeriod.weekly => 'Sales this week',
    ReportPeriod.monthly => 'Sales this month',
  };

  /// What one chart bar covers.
  String get unit => switch (period) {
    ReportPeriod.daily => 'time of day',
    ReportPeriod.weekly => 'day',
    ReportPeriod.monthly => 'week',
  };

  String get previousLabel => switch (period) {
    ReportPeriod.daily => 'yesterday',
    ReportPeriod.weekly => 'last week',
    ReportPeriod.monthly => 'last month',
  };

  bool get hasSales => sales > 0;

  /// Percent change against the previous period; null when there were no
  /// sales then, since a percentage of zero means nothing.
  int? get changePercent => previousSales == 0
      ? null
      : ((sales - previousSales) / previousSales * 100).round();

  int get averageOrder => completed == 0 ? 0 : (sales / completed).round();
  int get cashPercent => sales == 0 ? 0 : (cash / sales * 100).round();

  /// Share of finished orders that were delivered rather than cancelled.
  double get completionRate {
    final finished = completed + cancelled;
    return finished == 0 ? 0 : completed / finished;
  }

  int get peakIndex => _indexOf((a, b) => a > b);
  int get lowIndex => _indexOf((a, b) => a < b);
  int get peak => values[peakIndex];
  int get low => values[lowIndex];
  int get average =>
      values.isEmpty ? 0 : (values.reduce((a, b) => a + b) / values.length).round();

  int _indexOf(bool Function(int a, int b) better) {
    var best = 0;
    for (var i = 1; i < values.length; i++) {
      if (better(values[i], values[best])) best = i;
    }
    return best;
  }

  /// Builds the report for [period] around [now] from [orders].
  factory SalesReport.fromOrders(
    Iterable<Order> orders,
    ReportPeriod period,
    DateTime now,
  ) {
    final today = DateTime(now.year, now.month, now.day);
    final (start, end, previousStart) = switch (period) {
      ReportPeriod.daily => (
        today,
        today.add(const Duration(days: 1)),
        today.subtract(const Duration(days: 1)),
      ),
      ReportPeriod.weekly => (
        today.subtract(Duration(days: today.weekday - 1)),
        today.add(Duration(days: 8 - today.weekday)),
        today.subtract(Duration(days: today.weekday + 6)),
      ),
      ReportPeriod.monthly => (
        DateTime(now.year, now.month),
        DateTime(now.year, now.month + 1),
        DateTime(now.year, now.month - 1),
      ),
    };

    final buckets = _Buckets.forPeriod(period, start, end);
    final values = List<int>.filled(buckets.labels.length, 0);
    var sales = 0, previousSales = 0, gallons = 0, cash = 0, gcash = 0;
    var completed = 0, cancelled = 0;

    bool inRange(DateTime t, DateTime from, DateTime to) =>
        !t.isBefore(from) && t.isBefore(to);

    for (final order in orders) {
      if (order.status == OrderStatus.delivered) {
        final at = (order.proof?.deliveredAt ?? order.createdAt).toLocal();
        if (inRange(at, previousStart, start)) previousSales += order.total;
        if (!inRange(at, start, end)) continue;
        sales += order.total;
        gallons += order.quantity;
        completed++;
        if (order.payment == PaymentMethod.gcash) {
          gcash += order.total;
        } else {
          cash += order.total;
        }
        values[buckets.indexOf(at)] += order.total;
      } else if (order.status == OrderStatus.cancelled) {
        final at = (order.timeline[OrderStatus.cancelled] ?? order.createdAt)
            .toLocal();
        if (inRange(at, start, end)) cancelled++;
      }
    }

    return SalesReport(
      period: period,
      sales: sales,
      previousSales: previousSales,
      gallons: gallons,
      cash: cash,
      gcash: gcash,
      completed: completed,
      cancelled: cancelled,
      values: values,
      labels: buckets.labels,
      fullLabels: buckets.fullLabels,
    );
  }
}

/// How a period is split into chart bars.
class _Buckets {
  const _Buckets(this.labels, this.fullLabels, this.indexOf);

  final List<String> labels;
  final List<String> fullLabels;
  final int Function(DateTime time) indexOf;

  factory _Buckets.forPeriod(ReportPeriod period, DateTime start, DateTime end) {
    switch (period) {
      case ReportPeriod.daily:
        // Two-hour bars from 6 AM; earlier and later sales join the first
        // and last bar.
        const hours = [6, 8, 10, 12, 14, 16, 18];
        String short(int h) => '${h > 12 ? h - 12 : h}${h < 12 ? 'AM' : 'PM'}';
        String full(int h) =>
            '${h > 12 ? h - 12 : h} ${h < 12 ? 'AM' : 'PM'}';
        return _Buckets(
          [for (final h in hours) short(h)],
          [for (final h in hours) full(h)],
          (t) => ((t.hour - 6) ~/ 2).clamp(0, hours.length - 1),
        );
      case ReportPeriod.weekly:
        return _Buckets(
          const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
          const [
            'Monday',
            'Tuesday',
            'Wednesday',
            'Thursday',
            'Friday',
            'Saturday',
            'Sunday',
          ],
          (t) => t.weekday - 1,
        );
      case ReportPeriod.monthly:
        // Week 1 is days 1-7, week 2 days 8-14, and so on; a fifth bar
        // holds days 29-31 when the month has them.
        final days = end.subtract(const Duration(days: 1)).day;
        final weeks = (days / 7).ceil();
        return _Buckets(
          [for (var w = 1; w <= weeks; w++) 'Wk $w'],
          [for (var w = 1; w <= weeks; w++) 'Week $w'],
          (t) => ((t.day - 1) ~/ 7).clamp(0, weeks - 1),
        );
    }
  }
}
