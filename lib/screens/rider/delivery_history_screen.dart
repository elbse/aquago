import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../widgets/app_card.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import '../shared/order_detail_screen.dart';

class DeliveryHistoryScreen extends StatelessWidget {
  const DeliveryHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.riderHistory;
        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load delivery history.',
          child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Delivery history'),
            if (orders.isEmpty)
              AppCard(
                child: Text(
                  'No completed deliveries yet.',
                  style: context.tBody,
                ),
              ),
            for (final order in orders)
              AppCard(
                onTap: () => openOrderDetail(context, order),
                child: Column(
                  children: [
                    Row(
                      children: [
                        InitialsAvatar(order.customerName),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(order.customerName, style: context.tTitle),
                              Text(
                                '${order.id} · ${dayTimeLabel(order.proof?.deliveredAt ?? order.createdAt)}',
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        StatusChip.forOrder(order.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.camera,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'View proof',
                            style: context.tBody.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          ),
        );
      },
    );
  }
}
