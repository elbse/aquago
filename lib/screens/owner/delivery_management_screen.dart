import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/store_stream_state.dart';
import '../../widgets/status_chip.dart';
import '../shared/order_detail_screen.dart';

class DeliveryManagementScreen extends StatelessWidget {
  const DeliveryManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Deliveries')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final deliveries = store.orders
              .where(
                (o) =>
                    o.status == OrderStatus.accepted ||
                    o.status == OrderStatus.preparing ||
                    o.status == OrderStatus.outForDelivery,
              )
              .toList();
          final ridersOut = deliveries
              .where((o) => o.status == OrderStatus.outForDelivery)
              .map((o) => o.rider)
              .toSet()
              .length;

          return StoreStreamState(
            ready: store.ordersReady,
            error: store.ordersError,
            onRetry: store.retryOrders,
            errorLabel: 'Could not load deliveries.',
            child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              StatGrid(
                cards: [
                  StatCard(
                    icon: LucideIcons.truck,
                    label: 'Active deliveries',
                    value: '${deliveries.length}',
                  ),
                  StatCard(
                    icon: LucideIcons.motorbike,
                    label: 'Riders out',
                    value: '$ridersOut',
                  ),
                ],
              ),
              if (deliveries.isEmpty)
                AppCard(
                  child: Text('No active deliveries.', style: context.tBody),
                ),
              for (final order in deliveries)
                AppCard(
                  onTap: () => openOrderDetail(context, order, ownerMode: true),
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
                      Text(
                        '${order.id} · ${order.address}',
                        style: context.tBody,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (order.rider != null)
                            InitialsAvatar(order.rider!, size: 32)
                          else
                            const Icon(
                              LucideIcons.userRoundX,
                              color: AppColors.textSecondary,
                            ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              order.rider ?? 'Unassigned',
                              style: context.tBody,
                            ),
                          ),
                          const Icon(
                            LucideIcons.clock,
                            size: 15,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            order.schedule,
                            style: context.tBody.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
            ),
          );
        },
      ),
    );
  }
}
