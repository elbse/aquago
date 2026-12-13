import 'dart:io';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../models/order.dart';
import '../core/theme/app_colors.dart';

String fmtTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
}

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const AppCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final OrderStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      OrderStatus.pending => ('Pending', AppColors.orange),
      OrderStatus.accepted => ('Accepted', AppColors.blue),
      OrderStatus.preparing => ('Preparing', AppColors.warning),
      OrderStatus.outForDelivery => ('On the way', AppColors.blue),
      OrderStatus.delivered => ('Delivered', AppColors.green),
      OrderStatus.cancelled => ('Cancelled', AppColors.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class OrderTile extends StatelessWidget {
  final Order order;
  final VoidCallback? onTap;
  final bool showCustomer;
  const OrderTile({
    super.key,
    required this.order,
    this.onTap,
    this.showCustomer = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.id,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                if (showCustomer) Text(order.customerName),
                Text(
                  '${order.itemLabel} • ₱${order.total}',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
          StatusChip(order.status),
        ],
      ),
    );
  }
}

/// Shows the proof of delivery. Reused by Rider, Owner and Customer screens.
class ProofView extends StatelessWidget {
  final DeliveryProof proof;
  const ProofView(this.proof, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: proof.photoPath != null
              ? Image.file(
                  File(proof.photoPath!),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                )
              : Container(
                  height: 180,
                  width: double.infinity,
                  color: AppColors.border,
                  child: const Icon(LucideIcons.image, size: 48, color: Colors.grey),
                ),
        ),
        const SizedBox(height: 12),
        _row('Received by', proof.receivedBy),
        _row('Time', fmtTime(proof.deliveredAt)),
        _row('Cash collected', proof.cashCollected ? 'Yes' : 'No'),
        if (proof.containersDelivered != null)
          _row('Containers delivered', '${proof.containersDelivered}'),
        _row(
          'Empties collected',
          '${proof.emptiesCollected ?? proof.gallonsReturned}',
        ),
        if (proof.note.isNotEmpty) _row('Notes', proof.note),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              proof.photoPath != null ? LucideIcons.badgeCheck : LucideIcons.mapPinOff,
              size: 18,
              color: proof.photoPath != null ? AppColors.green : Colors.grey,
            ),
            const SizedBox(width: 6),
            Text(
              proof.photoPath != null
                  ? 'Location verified'
                  : 'Location not recorded',
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: const TextStyle(color: Colors.black54)),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
