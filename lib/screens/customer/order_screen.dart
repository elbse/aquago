import 'package:flutter/material.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../widgets/app_card.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/info_row.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import 'order_confirmation_screen.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, this.initialProduct, this.initialQty = 2});

  final Product? initialProduct;
  final int initialQty;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const _days = ['Today', 'Tomorrow'];
  static const _slots = [
    '8:00–10:00 AM',
    '10:00 AM–12:00 PM',
    '2:00–4:00 PM',
    '4:00–6:00 PM',
  ];

  late Product _product = widget.initialProduct ?? kProducts.first;
  late int _qty = widget.initialQty;
  late final TextEditingController _address;
  int _day = 0;
  int _slot = 2;
  PaymentMethod _payment = PaymentMethod.cash;

  @override
  void initState() {
    super.initState();
    _address = TextEditingController(
      text:
          AppStore.instance.currentUserProfile?.address ??
          'Blk 5 Lot 3, Brgy. Mintal',
    );
  }

  int get _fee => _qty >= kFreeDeliveryGallons ? 0 : kDeliveryFee;
  int get _subtotal => _product.price * _qty;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  void _placeOrder() {
    if (_address.text.trim().isEmpty) {
      showToast(context, 'Enter a delivery address.');
      return;
    }
    final order = AppStore.instance.placeOrder(
      product: _product,
      quantity: _qty,
      address: _address.text.trim(),
      schedule: '${_days[_day]}, ${_slots[_slot]}',
      payment: _payment,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OrderConfirmationScreen(order: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Place an order')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SectionHeader('Product'),
          for (final p in kProducts)
            ChoiceTile(
              title: p.name,
              subtitle: p.description,
              trailing: peso(p.price),
              icon: p.icon,
              selected: p == _product,
              onTap: () => setState(() => _product = p),
            ),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Quantity', style: context.tTitle),
                      Text(
                        '${peso(_product.price)} each',
                        style: context.tBody,
                      ),
                    ],
                  ),
                ),
                QtyStepper(
                  value: _qty,
                  max: 20,
                  onChanged: (v) => setState(() => _qty = v),
                ),
              ],
            ),
          ),
          const SectionHeader('Delivery'),
          CustomTextField(
            label: 'Delivery address',
            controller: _address,
            prefixIcon: Icons.place_outlined,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 16),
          Text(
            'Preferred date and time',
            style: context.tTitle.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 8),
          FilterBar(
            options: _days,
            selected: _day,
            onChanged: (i) => setState(() => _day = i),
          ),
          const SizedBox(height: 8),
          FilterBar(
            options: _slots,
            selected: _slot,
            onChanged: (i) => setState(() => _slot = i),
          ),
          const SectionHeader('Payment method'),
          ChoiceTile(
            title: 'Cash on delivery',
            selected: _payment == PaymentMethod.cash,
            onTap: () => setState(() => _payment = PaymentMethod.cash),
          ),
          ChoiceTile(
            title: 'GCash',
            selected: _payment == PaymentMethod.gcash,
            onTap: () => setState(() => _payment = PaymentMethod.gcash),
          ),
          const SizedBox(height: 4),
          AppCard(
            child: Column(
              children: [
                InfoRow('$_qty × ${_product.name}', peso(_subtotal)),
                InfoRow('Delivery fee', _fee == 0 ? 'Free' : peso(_fee)),
                const Divider(height: 20),
                InfoRow('Total', peso(_subtotal + _fee), bold: true),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: CustomButton(label: 'Place order', onPressed: _placeOrder),
        ),
      ),
    );
  }
}
