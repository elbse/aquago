import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/order_timeline.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/status_chip.dart';

/// Shared by all roles. The owner sees action buttons (ownerMode: true).
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({
    super.key,
    required this.order,
    this.ownerMode = false,
  });

  final Order order;
  final bool ownerMode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Order ${order.id}')),
      body: ListenableBuilder(
        listenable: AppStore.instance,
        builder: (context, _) {
          final proof = order.proof;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.customerName,
                            style: context.tTitle.copyWith(fontSize: 16),
                          ),
                          Text(order.phone, style: context.tBody),
                        ],
                      ),
                    ),
                    StatusChip.forOrder(order.status),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Progress', style: context.tTitle),
                    const SizedBox(height: 14),
                    OrderTimeline(order: order),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  children: [
                    InfoRow(order.itemLabel, peso(order.subtotal)),
                    InfoRow(
                      'Delivery fee',
                      order.deliveryFee == 0 ? 'Free' : peso(order.deliveryFee),
                    ),
                    const Divider(height: 20),
                    InfoRow('Total', peso(order.total), bold: true),
                    InfoRow('Payment', order.payment.label),
                    InfoRow('Schedule', order.schedule),
                    if (ownerMode)
                      InfoRow('Rider', order.rider ?? 'Unassigned'),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Delivery address', style: context.tTitle),
                    const SizedBox(height: 2),
                    Text(order.address, style: context.tBody),
                    if (order.notes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('Instructions', style: context.tTitle),
                      const SizedBox(height: 2),
                      Text(order.notes, style: context.tBody),
                    ],
                  ],
                ),
              ),
              if (proof != null)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Proof of delivery', style: context.tTitle),
                      const SizedBox(height: 10),
                      ProofPhoto(
                        proof: proof,
                        orderId: order.id,
                        stamp:
                            '${dayTimeLabel(proof.deliveredAt)} · ${order.address}',
                      ),
                      const SizedBox(height: 8),
                      InfoRow('Received by', proof.receivedBy),
                      InfoRow('Delivered by', order.rider ?? 'Station staff'),
                      InfoRow('Delivered at', dayTimeLabel(proof.deliveredAt)),
                      InfoRow(
                        'Payment collected',
                        order.payment == PaymentMethod.gcash
                            ? 'Paid by GCash'
                            : (proof.cashCollected
                                  ? peso(order.total)
                                  : 'Not recorded'),
                      ),
                      InfoRow(
                        'Empty gallons returned',
                        '${proof.gallonsReturned}',
                      ),
                      if (proof.note.isNotEmpty) InfoRow('Note', proof.note),
                    ],
                  ),
                ),
              if (!ownerMode) CustomerCancelOrderButton(order: order),
              if (ownerMode && order.isActive) OrderActions(order: order),
              if (ownerMode && order.status == OrderStatus.delivered)
                CustomButton(
                  label: 'Report an issue',
                  isOutlined: true,
                  icon: LucideIcons.flag,
                  onPressed: () => showToast(
                    context,
                    'Issue reporting arrives with the backend.',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Opens the order detail screen. Owners get the action buttons.
void openOrderDetail(
  BuildContext context,
  Order order, {
  bool ownerMode = false,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrderDetailScreen(order: order, ownerMode: ownerMode),
    ),
  );
}
