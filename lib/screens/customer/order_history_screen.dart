import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import '../shared/order_detail_screen.dart';
import 'order_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  static const _filters = ['All', 'Active', 'Delivered', 'Cancelled'];
  int _filter = 0;

  bool _matches(Order o) => switch (_filter) {
    1 => o.isActive,
    2 => o.status == OrderStatus.delivered,
    3 => o.status == OrderStatus.cancelled,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.myOrders.where(_matches).toList();
        return StoreStreamState(
          ready: store.ordersReady,
          error: store.ordersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load your orders.',
          child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('My orders'),
            FilterBar(
              options: _filters,
              selected: _filter,
              onChanged: (i) => setState(() => _filter = i),
            ),
            const SizedBox(height: 16),
            if (orders.isEmpty)
              AppCard(child: Text('No orders here yet.', style: context.tBody)),
            for (final order in orders)
              AppCard(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => OrderDetailScreen(order: order),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          order.itemLabel,
                          style: context.tTitle.copyWith(fontSize: 15),
                        ),
                        StatusChip.forOrder(order.status),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${order.id} · ${dayLabel(order.createdAt)}',
                      style: context.tBody,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          peso(order.total),
                          style: context.tTitle.copyWith(fontSize: 16),
                        ),
                        if (!order.isActive)
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => OrderScreen(
                                  initialProduct: order.product,
                                  initialQty: order.quantity,
                                ),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              minimumSize: const Size(0, 36),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('Reorder'),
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
    );
  }
}
