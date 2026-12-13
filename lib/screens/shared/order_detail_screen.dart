import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/order_timeline.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../customer/gcash_payment_screen.dart';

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
              // Customer
              AppCard(
                child: Row(
                  children: [
                    InitialsAvatar(order.customerName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.customerName,
                            style: context.tTitle.copyWith(fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.phone,
                                size: 13,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                order.phone,
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    StatusChip.forOrder(order.status),
                  ],
                ),
              ),

              // Progress
              const SectionHeader('Progress'),
              AppCard(child: OrderTimeline(order: order)),

              // Summary
              const SectionHeader('Order summary'),
              AppCard(
                child: Column(
                  children: [
                    for (final item in order.items)
                      InfoRow(item.label, peso(item.subtotal)),
                    if (order.isPickup) InfoRow(order.itemLabel, ''),
                    InfoRow(
                      order.isPickup ? 'Pickup fee' : 'Delivery fee',
                      order.deliveryFee == 0 ? 'Free' : peso(order.deliveryFee),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Total',
                            style: context.tTitle.copyWith(fontSize: 16),
                          ),
                        ),
                        Text(
                          peso(order.total),
                          style: context.tTitle.copyWith(
                            fontSize: 20,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InfoRow('Payment', order.paymentSummary),
                    if (order.gcashReference != null)
                      InfoRow('GCash reference', order.gcashReference!),
                    InfoRow('Schedule', order.schedule),
                    if (ownerMode)
                      InfoRow('Rider', order.rider ?? 'Unassigned'),
                  ],
                ),
              ),

              // Address
              const SectionHeader('Delivery address'),
              AppCard(
                child: Column(
                  children: [
                    _IconBlock(
                      icon: LucideIcons.mapPin,
                      title: 'Address',
                      text: order.address,
                    ),
                    if (order.notes.isNotEmpty) ...[
                      const Divider(height: 24),
                      _IconBlock(
                        icon: LucideIcons.stickyNote,
                        title: 'Instructions',
                        text: order.notes,
                      ),
                    ],
                  ],
                ),
              ),

              // Proof
              if (proof != null) ...[
                const SectionHeader('Proof of delivery'),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: ProofPhoto(
                          proof: proof,
                          orderId: order.id,
                          stamp:
                              '${dayTimeLabel(proof.deliveredAt)} · ${order.address}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      InfoRow('Received by', proof.receivedBy),
                      InfoRow('Delivered by', order.rider ?? 'Station staff'),
                      InfoRow('Delivered at', dayTimeLabel(proof.deliveredAt)),
                      InfoRow(
                        'Payment collected',
                        order.payment == PaymentMethod.gcash
                            ? (order.isGcashPaid
                                  ? 'Paid by GCash'
                                  : 'GCash, not confirmed yet')
                            : (proof.cashCollected
                                  ? peso(order.total)
                                  : 'Not recorded'),
                      ),
                      if (proof.containersSold == null &&
                          proof.containersDelivered != null)
                        InfoRow(
                          'Containers delivered',
                          '${proof.containersDelivered}',
                        ),
                      if (proof.containersSold != null &&
                          (proof.containersDelivered ?? 0) > 0)
                        InfoRow(
                          'Refills delivered',
                          '${proof.containersDelivered}',
                        ),
                      if ((proof.containersSold ?? 0) > 0)
                        InfoRow(
                          'New containers sold',
                          '${proof.containersSold}',
                        ),
                      InfoRow(
                        'Empties collected',
                        '${proof.emptiesCollected ?? proof.gallonsReturned}',
                      ),
                      if (proof.note.isNotEmpty) InfoRow('Note', proof.note),
                    ],
                  ),
                ),
              ],

              if (!ownerMode &&
                  order.payment == PaymentMethod.gcash &&
                  order.status != OrderStatus.cancelled &&
                  !order.isGcashPaid)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: CustomButton(
                    label: order.paymentStatus == PaymentStatus.submitted
                        ? 'Update GCash reference'
                        : 'Pay with GCash',
                    icon: LucideIcons.qrCode,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GcashPaymentScreen(order: order),
                      ),
                    ),
                  ),
                ),
              if (ownerMode &&
                  order.payment == PaymentMethod.gcash &&
                  order.paymentStatus == PaymentStatus.submitted)
                _GcashReviewCard(order: order),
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

/// Owner checks the customer's GCash reference number against the
/// station's GCash history, then confirms or rejects it.
class _GcashReviewCard extends StatefulWidget {
  const _GcashReviewCard({required this.order});

  final Order order;

  @override
  State<_GcashReviewCard> createState() => _GcashReviewCardState();
}

class _GcashReviewCardState extends State<_GcashReviewCard> {
  bool _busy = false;

  Future<void> _review(bool approve) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AppStore.instance.reviewGcashPayment(
        widget.order,
        approve: approve,
      );
      if (!mounted) return;
      showToast(
        context,
        approve
            ? 'Payment confirmed'
            : 'Payment rejected. The customer will be asked to send it again.',
      );
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Check GCash payment', style: context.tTitle),
            const SizedBox(height: 4),
            Text(
              'Find this reference number and ${peso(order.total)} in your '
              'GCash transaction history before confirming.',
              style: context.tBody,
            ),
            const SizedBox(height: 10),
            InfoRow('Reference', order.gcashReference ?? '-', bold: true),
            InfoRow('Amount', peso(order.total)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    label: 'Not found',
                    isOutlined: true,
                    onPressed: _busy ? () {} : () => _review(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    label: 'Confirm paid',
                    isLoading: _busy,
                    onPressed: () => _review(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon tile with a title and text, same style as the rider screens.
class _IconBlock extends StatelessWidget {
  const _IconBlock({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.tBody.copyWith(fontSize: 12)),
              const SizedBox(height: 2),
              Text(text, style: context.tTitle.copyWith(fontSize: 14)),
            ],
          ),
        ),
      ],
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