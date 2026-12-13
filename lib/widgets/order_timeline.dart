import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/format.dart';
import '../models/order.dart';

/// Order progress: a headline with a segmented bar, then one row per step
/// (placed, accepted, preparing, on the way, delivered). Reached steps are
/// green with their time, the latest one is highlighted, later ones wait.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order});

  final Order order;

  static const _flow = [
    OrderStatus.pending,
    OrderStatus.accepted,
    OrderStatus.preparing,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
  ];

  @override
  Widget build(BuildContext context) {
    final steps = [for (final status in _flow) _StepInfo.of(status, order)];
    if (order.status == OrderStatus.cancelled) {
      return _CancelledView(order: order, steps: steps);
    }

    final reached = _flow.indexOf(order.status).clamp(0, _flow.length - 1);
    final delivered = order.status == OrderStatus.delivered;
    final headline = steps[reached];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          icon: headline.icon,
          title: headline.headline,
          subtitle: headline.detail,
          step: reached + 1,
          total: _flow.length,
          done: delivered,
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < steps.length; i++)
          _StepRow(
            info: steps[i],
            state: i < reached || delivered
                ? _StepState.done
                : i == reached
                ? _StepState.current
                : _StepState.upcoming,
            time: _timeOf(steps[i].status),
            isLast: i == steps.length - 1,
          ),
      ],
    );
  }

  DateTime? _timeOf(OrderStatus status) =>
      order.timeline[status] ??
      (status == OrderStatus.pending ? order.createdAt : null);
}

/// What a step is called and says, for deliveries and pickups.
class _StepInfo {
  const _StepInfo({
    required this.status,
    required this.icon,
    required this.title,
    required this.headline,
    required this.detail,
  });

  final OrderStatus status;
  final IconData icon;

  /// Short step label in the list.
  final String title;

  /// Sentence shown at the top while this is the latest step.
  final String headline;
  final String detail;

  factory _StepInfo.of(OrderStatus status, Order order) {
    final pickup = order.isPickup;
    final rider = order.rider;
    final receivedBy = order.proof?.receivedBy ?? '';
    return switch (status) {
      OrderStatus.pending => _StepInfo(
        status: status,
        icon: LucideIcons.receiptText,
        title: pickup ? 'Pickup requested' : 'Order placed',
        headline: pickup ? 'Pickup requested' : 'Order placed',
        detail: 'Waiting for the station to confirm.',
      ),
      OrderStatus.accepted => _StepInfo(
        status: status,
        icon: LucideIcons.circleCheck,
        title: 'Accepted',
        headline: pickup ? 'Pickup confirmed' : 'Order confirmed',
        detail: pickup
            ? 'The station will send a rider.'
            : 'The station will start preparing it soon.',
      ),
      OrderStatus.preparing => _StepInfo(
        status: status,
        icon: pickup ? LucideIcons.clipboardList : LucideIcons.packageCheck,
        title: pickup ? 'Scheduling' : 'Preparing',
        headline: pickup ? 'Scheduling your pickup' : 'Preparing your order',
        detail: pickup
            ? 'A rider is being lined up.'
            : 'Your water is being filled and sealed.',
      ),
      OrderStatus.outForDelivery => _StepInfo(
        status: status,
        icon: LucideIcons.truck,
        title: pickup ? 'Rider on the way' : 'Out for delivery',
        headline: pickup ? 'Rider on the way' : 'On the way to you',
        detail: rider == null
            ? (pickup
                  ? 'The rider is coming to collect your empties.'
                  : 'Your order is on the road.')
            : (pickup
                  ? '$rider is coming to collect your empties.'
                  : '$rider is bringing your order.'),
      ),
      OrderStatus.delivered => _StepInfo(
        status: status,
        icon: LucideIcons.house,
        title: pickup ? 'Collected' : 'Delivered',
        headline: pickup ? 'Empties collected' : 'Delivered',
        detail: receivedBy.isEmpty
            ? (pickup ? 'Thank you for returning them.' : 'Enjoy your water!')
            : (pickup
                  ? 'Handed over by $receivedBy.'
                  : 'Received by $receivedBy.'),
      ),
      OrderStatus.cancelled => _StepInfo(
        status: status,
        icon: LucideIcons.circleX,
        title: 'Cancelled',
        headline: 'Cancelled',
        detail: '',
      ),
    };
  }
}

enum _StepState { done, current, upcoming }

class _Header extends StatelessWidget {
  const _Header({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.step,
    required this.total,
    required this.done,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final int step;
  final int total;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = done ? AppColors.success : AppColors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: done ? const Color(0xFFDCFCE7) : AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tTitle.copyWith(fontSize: 17)),
                  Text(subtitle, style: context.tBody.copyWith(fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 6,
                  decoration: BoxDecoration(
                    color: i < step ? color : AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          done ? 'Completed' : 'Step $step of $total',
          style: context.tBody.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: done ? AppColors.success : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.info,
    required this.state,
    required this.time,
    required this.isLast,
  });

  final _StepInfo info;
  final _StepState state;
  final DateTime? time;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final done = state == _StepState.done;
    final current = state == _StepState.current;
    final lineColor = done ? AppColors.success : AppColors.border;
    final trailing = time != null && state != _StepState.upcoming
        ? timeLabel(time!)
        : current
        ? 'Now'
        : null;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                _Marker(icon: info.icon, state: state),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: lineColor,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: isLast ? 0 : 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      info.title,
                      style: context.tTitle.copyWith(
                        fontSize: 14,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                        color: current
                            ? AppColors.primary
                            : done
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (trailing != null)
                    Container(
                      padding: current && time == null
                          ? const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            )
                          : EdgeInsets.zero,
                      decoration: current && time == null
                          ? BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(999),
                            )
                          : null,
                      child: Text(
                        trailing,
                        style: context.tBody.copyWith(
                          fontSize: 12,
                          fontWeight: current ? FontWeight.w600 : null,
                          color: current
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Marker extends StatelessWidget {
  const _Marker({required this.icon, required this.state});

  final IconData icon;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      _StepState.done => Container(
        width: 30,
        height: 30,
        decoration: const BoxDecoration(
          color: AppColors.success,
          shape: BoxShape.circle,
        ),
        child: const Icon(LucideIcons.check, size: 16, color: Colors.white),
      ),
      _StepState.current => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.25),
              spreadRadius: 4,
            ),
          ],
        ),
        child: Icon(icon, size: 15, color: Colors.white),
      ),
      _StepState.upcoming => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border, width: 2),
        ),
        child: Icon(icon, size: 14, color: AppColors.dotInactive),
      ),
    };
  }
}

class _CancelledView extends StatelessWidget {
  const _CancelledView({required this.order, required this.steps});

  final Order order;
  final List<_StepInfo> steps;

  @override
  Widget build(BuildContext context) {
    final at = order.timeline[OrderStatus.cancelled];
    final what = order.isPickup ? 'pickup' : 'order';
    // The steps the order got through before it was cancelled.
    final reached = [
      for (final step in steps)
        if (step.status != OrderStatus.delivered &&
            (order.timeline[step.status] != null ||
                step.status == OrderStatus.pending))
          step,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.circleX, color: AppColors.errorText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This $what was cancelled',
                      style: context.tTitle.copyWith(
                        color: AppColors.errorText,
                      ),
                    ),
                    if (at != null)
                      Text(
                        'Cancelled at ${timeLabel(at)}.',
                        style: context.tBody.copyWith(fontSize: 12),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < reached.length; i++)
          _StepRow(
            info: reached[i],
            state: _StepState.done,
            time:
                order.timeline[reached[i].status] ??
                (reached[i].status == OrderStatus.pending
                    ? order.createdAt
                    : null),
            isLast: i == reached.length - 1,
          ),
      ],
    );
  }
}
