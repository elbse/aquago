import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/order_lifecycle.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import 'delivery_details_screen.dart';

class AssignedDeliveriesScreen extends StatelessWidget {
  const AssignedDeliveriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.riderOrders;
        final preparing = orders
            .where((order) => order.status == OrderStatus.preparing)
            .toList(growable: false);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Deliveries'),
            if (preparing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton.icon(
                  onPressed: () => _startTrip(context, preparing),
                  icon: const Icon(Icons.local_shipping_rounded),
                  label: Text('Start trip (${preparing.length} orders)'),
                ),
              ),
            if (orders.isEmpty)
              AppCard(
                child: Text(
                  'No deliveries assigned right now.',
                  style: context.tBody,
                ),
              ),
            for (final order in orders) _DeliveryCard(order: order),
          ],
        );
      },
    );
  }
}

Future<void> _startTrip(BuildContext context, List<Order> orders) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Start trip?'),
      content: Text(
        'Mark all ${orders.length} preparing orders as out for delivery?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Start trip'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  var started = 0;
  final skipped = <String>[];
  for (final order in orders) {
    try {
      AppStore.instance.setStatus(order, OrderStatus.outForDelivery);
      started++;
    } on LifecycleException catch (error) {
      skipped.add('${order.id}: ${error.message}');
    }
  }

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Trip started'),
      content: Text(
        [
          '$started orders started.',
          if (skipped.isNotEmpty) 'Skipped:\n${skipped.join('\n')}',
        ].join('\n\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return AppCard(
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
          const SizedBox(height: 6),
          _Line(Icons.phone_outlined, order.phone),
          _Line(Icons.place_outlined, order.address),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${order.quantity} gallons · ${order.payment == PaymentMethod.gcash ? 'GCash, paid' : 'Cash on delivery'}',
                  style: context.tBody,
                ),
                Text(
                  peso(order.total),
                  style: context.tTitle.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
          if (order.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Line(Icons.sticky_note_2_outlined, order.notes),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showToast(
                    context,
                    'Opening directions to ${order.address}…',
                  ),
                  icon: const Icon(Icons.navigation_rounded, size: 18),
                  label: const Text('Navigate'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DeliveryDetailsScreen(order: order),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('View details'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: context.tBody)),
        ],
      ),
    );
  }
}
