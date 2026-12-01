import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/text_styles.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/order_card.dart';
import '../../widgets/store_stream_state.dart';
import '../shared/order_detail_screen.dart';

class OrderManagementScreen extends StatefulWidget {
  const OrderManagementScreen({
    super.key,
    this.initialFilter = 0,
    this.onOpenDispatch,
  });

  final int initialFilter;
  final VoidCallback? onOpenDispatch;

  @override
  State<OrderManagementScreen> createState() => _OrderManagementScreenState();
}

class _OrderManagementScreenState extends State<OrderManagementScreen> {
  static const _filters = [
    'All',
    'Pending',
    'Preparing',
    'Out for Delivery',
    'Delivered',
  ];
  late int _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  bool _matches(Order o) => switch (_filter) {
    1 => o.status == OrderStatus.pending,
    2 => o.status == OrderStatus.accepted || o.status == OrderStatus.preparing,
    3 => o.status == OrderStatus.outForDelivery,
    4 => o.status == OrderStatus.delivered,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        actions: [
          IconButton(
            tooltip: 'Dispatch board',
            onPressed: widget.onOpenDispatch,
            icon: const Icon(LucideIcons.route),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final orders = store.orders.where(_matches).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return StoreStreamState(
            ready: store.ordersReady,
            error: store.ordersError,
            onRetry: store.retryOrders,
            errorLabel: 'Could not load orders.',
            child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              FilterBar(
                options: _filters,
                selected: _filter,
                onChanged: (i) => setState(() => _filter = i),
              ),
              const SizedBox(height: 16),
              if (orders.isEmpty)
                AppCard(
                  child: Text('No orders in this list.', style: context.tBody),
                ),
              for (final order in orders)
                OrderCard(
                  order: order,
                  onTap: () => openOrderDetail(context, order, ownerMode: true),
                ),
            ],
            ),
          );
        },
      ),
    );
  }
}
