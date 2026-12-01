import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/customer.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';
import '../shared/order_detail_screen.dart';

class CustomerDetailScreen extends StatelessWidget {
  const CustomerDetailScreen({super.key, required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Customer')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final orders =
              store.orders
                  .where(
                    (o) =>
                        customer.id.isNotEmpty &&
                        o.customerId == customer.id,
                  )
                  .toList()
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return StoreStreamState(
            ready: store.ordersReady,
            error: store.ordersError,
            onRetry: store.retryOrders,
            errorLabel: 'Could not load this customer’s orders.',
            child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Center(
                child: Column(
                  children: [
                    InitialsAvatar(customer.name, size: 72, filled: true),
                    const SizedBox(height: 12),
                    Text(customer.name, style: context.tBig),
                    Text(customer.phone, style: context.tBody),
                    Text(customer.address, style: context.tBody),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              StatGrid(
                cards: [
                  StatCard(
                    icon: LucideIcons.receiptText,
                    label: 'Total orders',
                    value: '${customer.orders}',
                  ),
                  StatCard(
                    icon: LucideIcons.walletCards,
                    label: 'Balance',
                    value: peso(customer.balance),
                  ),
                  StatCard(
                    icon: LucideIcons.droplet,
                    label: 'Gallons held',
                    value: '${customer.gallons}',
                  ),
                ],
              ),
              CustomButton(
                label: 'Call customer',
                isOutlined: true,
                icon: LucideIcons.phone,
                onPressed: () =>
                    showToast(context, 'Calling ${customer.name}…'),
              ),
              const SectionHeader('Orders'),
              if (orders.isEmpty)
                AppCard(child: Text('No orders yet.', style: context.tBody)),
              for (final order in orders)
                AppCard(
                  onTap: () => openOrderDetail(context, order, ownerMode: true),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(order.itemLabel, style: context.tTitle),
                            Text(
                              '${order.id} · ${dayLabel(order.createdAt)}',
                              style: context.tBody,
                            ),
                          ],
                        ),
                      ),
                      StatusChip.forOrder(order.status),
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
