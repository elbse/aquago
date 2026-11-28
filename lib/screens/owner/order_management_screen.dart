import 'package:flutter/material.dart';

import '../../core/theme/text_styles.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/order_card.dart';
import '../../widgets/section_header.dart';
import '../shared/order_detail_screen.dart';

class OrderManagementScreen extends StatefulWidget {
  const OrderManagementScreen({super.key});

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
  int _filter = 0;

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

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.orders.where(_matches).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Orders'),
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
        );
      },
    );
  }
}
