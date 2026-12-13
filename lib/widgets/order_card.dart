import 'package:lucide_icons_flutter/lucide_icons.dart';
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
    final soft = context.tBody.copyWith(
      fontSize: 12.5,
      color: AppColors.textSecondary,
    );

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Name and status
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  order.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tTitle.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              StatusChip.forOrder(order.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${order.id} · ${order.itemLabel} · ${order.payment.shortLabel}',
            style: context.tBody.copyWith(fontWeight: FontWeight.w600),
          ),
          if (order.payment == PaymentMethod.gcash &&
              order.paymentStatus == PaymentStatus.submitted) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  LucideIcons.badgeAlert,
                  size: 15,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 6),
                Text(
                  'GCash payment to check',
                  style: context.tBody.copyWith(
                    fontSize: 12.5,
                    color: AppColors.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),

          // Rider and address
          if (order.rider != null) ...[
            Row(
              children: [
                const Icon(
                  LucideIcons.userRound,
                  size: 15,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('Rider: ${order.rider}', style: soft),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              const Icon(
                LucideIcons.mapPin,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  order.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: soft,
                ),
              ),
            ],
          ),

          // Divider
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFEEF2F6)),
          ),

          // Schedule on the left, price on the right
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                LucideIcons.clock,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  order.schedule,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: soft,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                peso(order.total),
                textAlign: TextAlign.right,
                style: context.tTitle.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),

          if (showActions && order.isActive) ...[
            const SizedBox(height: 12),
            OrderActions(order: order),
          ],
        ],
      ),
    );
  }
}