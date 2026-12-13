import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/role_shell.dart';

class DeliveryConfirmedScreen extends StatelessWidget {
  const DeliveryConfirmedScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final proof = order.proof!;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          children: [
            Center(
              child: Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.circleCheck,
                  size: 50,
                  color: AppColors.success,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Delivery confirmed',
              textAlign: TextAlign.center,
              style: context.tHeading,
            ),
            Text(
              '${order.id} · ${order.customerName}',
              textAlign: TextAlign.center,
              style: context.tBody,
            ),
            const SizedBox(height: 20),
            ProofPhoto(
              proof: proof,
              orderId: order.id,
              stamp: '${dayTimeLabel(proof.deliveredAt)} · ${order.address}',
              height: 170,
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                children: [
                  InfoRow('Received by', proof.receivedBy),
                  InfoRow('Delivered', dayTimeLabel(proof.deliveredAt)),
                  InfoRow(
                    'Payment',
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
                    InfoRow('Containers delivered', '${proof.containersDelivered}'),
                  if (proof.containersSold != null &&
                      (proof.containersDelivered ?? 0) > 0)
                    InfoRow('Refills delivered', '${proof.containersDelivered}'),
                  if ((proof.containersSold ?? 0) > 0)
                    InfoRow('New containers sold', '${proof.containersSold}'),
                  InfoRow(
                    'Empties collected',
                    '${proof.emptiesCollected ?? proof.gallonsReturned}',
                  ),
                ],
              ),
            ),
            CustomButton(
              label: 'Back to deliveries',
              onPressed: () {
                final shell = RoleShell.of(context);
                Navigator.of(context).popUntil((route) => route.isFirst);
                shell?.goTo(1);
              },
            ),
          ],
        ),
      ),
    );
  }
}
