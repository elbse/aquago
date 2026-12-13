import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/settings_validators.dart';
import '../../services/gcash_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/info_row.dart';
import '../../widgets/section_header.dart';
import 'order_confirmation_screen.dart';

/// Pay an order by scanning the station's GCash QR code, then send the
/// reference number so the station can confirm it. This is a manual check,
/// not a GCash API integration.
class GcashPaymentScreen extends StatefulWidget {
  const GcashPaymentScreen({
    super.key,
    required this.order,
    this.afterOrder = false,
  });

  final Order order;

  /// Opened straight after placing the order: leaving goes to the order
  /// confirmation instead of back.
  final bool afterOrder;

  @override
  State<GcashPaymentScreen> createState() => _GcashPaymentScreenState();
}

class _GcashPaymentScreenState extends State<GcashPaymentScreen> {
  final _form = GlobalKey<FormState>();
  final _reference = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reference.text = widget.order.gcashReference ?? '';
  }

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  void _leave() {
    if (widget.afterOrder) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OrderConfirmationScreen(order: widget.order),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _send() async {
    if (_sending || !_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await AppStore.instance.submitGcashPayment(widget.order, _reference.text);
      if (!mounted) return;
      showToast(context, 'Reference sent. The station will confirm it soon.');
      _leave();
    } catch (error) {
      if (!mounted) return;
      showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _copy(String value, String what) {
    Clipboard.setData(ClipboardData(text: value));
    showToast(context, '$what copied');
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return PopScope(
      canPop: !widget.afterOrder,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Pay with GCash')),
        body: ListenableBuilder(
          listenable: GcashSettingsService.instance,
          builder: (context, _) {
            final service = GcashSettingsService.instance;
            final gcash = service.settings;
            if (service.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            return Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  AppCard(
                    child: Column(
                      children: [
                        Text('Amount to pay', style: context.tBody),
                        const SizedBox(height: 4),
                        Text(
                          peso(order.total),
                          style: context.tHeading.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Order ${order.id}', style: context.tBody),
                        if (order.paymentStatus ==
                            PaymentStatus.rejected) ...[
                          const SizedBox(height: 10),
                          Text(
                            'The station could not find your last reference '
                            'number. Check it and send it again.',
                            textAlign: TextAlign.center,
                            style: context.tBody.copyWith(
                              color: AppColors.errorText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!gcash.isReady)
                    AppCard(
                      child: Text(
                        'The station has not set up its GCash QR code yet. '
                        'You can pay the rider in cash when your order '
                        'arrives.',
                        style: context.tBody,
                      ),
                    )
                  else ...[
                    const SectionHeader('Scan to pay'),
                    AppCard(
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Image.memory(
                              gcash.qrImage!,
                              width: 240,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (gcash.accountName.isNotEmpty)
                            InfoRow('Account name', gcash.accountName),
                          if (gcash.accountNumber.isNotEmpty)
                            InkWell(
                              onTap: () =>
                                  _copy(gcash.accountNumber, 'GCash number'),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: InfoRow(
                                      'GCash number',
                                      gcash.accountNumber,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    LucideIcons.copy,
                                    size: 16,
                                    color: AppColors.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SectionHeader('How to pay'),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Step(
                            1,
                            'Open GCash and tap Pay QR. Scan this code from '
                            'another phone, or screenshot it and choose '
                            'Upload QR.',
                          ),
                          _Step(2, 'Pay exactly ${peso(order.total)}.'),
                          _Step(
                            3,
                            'Copy the reference number from your GCash '
                            'receipt and enter it below.',
                          ),
                        ],
                      ),
                    ),
                    const SectionHeader('Reference number'),
                    CustomTextField(
                      label: 'GCash reference number',
                      hint: 'e.g. 1234 567 890123',
                      controller: _reference,
                      keyboardType: TextInputType.number,
                      prefixIcon: LucideIcons.receipt,
                      validator: validateGcashReference,
                    ),
                    const SizedBox(height: 16),
                    CustomButton(
                      label: order.paymentStatus == PaymentStatus.submitted
                          ? 'Update reference number'
                          : 'I have paid',
                      isLoading: _sending,
                      onPressed: _send,
                    ),
                  ],
                  const SizedBox(height: 12),
                  CustomButton(
                    label: widget.afterOrder ? 'Pay later' : 'Back',
                    isOutlined: true,
                    onPressed: _leave,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: AppColors.primaryLight,
            child: Text(
              '$number',
              style: context.tBody.copyWith(
                fontSize: 12,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: context.tBody)),
        ],
      ),
    );
  }
}
