import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/format.dart';
import '../models/order.dart';
import 'app_card.dart';
import 'order_actions.dart';
import 'status_chip.dart';

/// Order summary card used in the owner's lists.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.onTap,
    this.showActions = true,
  });

  final Order order;
  final VoidCallback onTap;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                order.customerName,
                style: context.tTitle.copyWith(fontSize: 15),
              ),
              StatusChip.forOrder(order.status),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${order.id} · ${order.itemLabel} · ${order.payment.shortLabel}',
            style: context.tBody,
          ),
          if (order.rider != null) ...[
            const SizedBox(height: 4),
            Text('Rider: ${order.rider}', style: context.tBody),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.place_outlined,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Expanded(child: Text(order.address, style: context.tBody)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                peso(order.total),
                style: context.tTitle.copyWith(fontSize: 16),
              ),
              Text(order.schedule, style: context.tBody.copyWith(fontSize: 12)),
            ],
          ),
          if (showActions && order.isActive) ...[
            const SizedBox(height: 10),
            OrderActions(order: order),
          ],
        ],
      ),
    );
  }
}
