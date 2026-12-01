import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/format.dart';
import '../models/order.dart';

/// Vertical stepper: placed, accepted, preparing, out for delivery, delivered.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order});

  final Order order;

  static const List<(OrderStatus, String)> _steps = [
    (OrderStatus.pending, 'Order placed'),
    (OrderStatus.accepted, 'Order accepted'),
    (OrderStatus.preparing, 'Preparing'),
    (OrderStatus.outForDelivery, 'Out for delivery'),
    (OrderStatus.delivered, 'Delivered'),
  ];

  @override
  Widget build(BuildContext context) {
    if (order.status == OrderStatus.cancelled) {
      return Text('This order was cancelled.', style: context.tBody);
    }
    final current = order.status.index;
    final delivered = order.status == OrderStatus.delivered;

    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          _Step(
            title: _steps[i].$2,
            time: order.timeline[_steps[i].$1],
            done: i == 0 || i < current || delivered,
            current: !(i == 0 || i < current || delivered) && i == current,
            isLast: i == _steps.length - 1,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.title,
    required this.time,
    required this.done,
    required this.current,
    required this.isLast,
  });

  final String title;
  final DateTime? time;
  final bool done;
  final bool current;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final subtitle = time != null
        ? timeLabel(time!)
        : (current ? 'In progress' : 'Waiting');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              _Dot(done: done, current: current),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: done ? AppColors.success : AppColors.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.tTitle.copyWith(
                      color: done || current
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                  Text(subtitle, style: context.tBody.copyWith(fontSize: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.done, required this.current});

  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    if (done) {
      return Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: AppColors.success,
          shape: BoxShape.circle,
        ),
        child: const Icon(LucideIcons.check, size: 16, color: Colors.white),
      );
    }
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: current ? AppColors.primaryLight : AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: current ? AppColors.primary : AppColors.dotInactive,
          width: 2,
        ),
      ),
      child: current
          ? const Icon(
              LucideIcons.truck,
              size: 13,
              color: AppColors.primary,
            )
          : null,
    );
  }
}
