import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/container_ledger.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/settings_validators.dart';
import '../../models/station_settings.dart';
import '../../services/address_service.dart';
import '../../services/gcash_settings_service.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/product_image.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import 'order_form_sections.dart';
import 'gcash_payment_screen.dart';
import 'order_confirmation_screen.dart';

const _maxPerProduct = 20;

class OrderScreen extends StatefulWidget {
  const OrderScreen({
    super.key,
    this.initialProduct,
    this.initialQty = 2,
    this.initialItems,
  });

  /// Starts the order with this product (quick order from Home).
  final Product? initialProduct;
  final int initialQty;

  /// Starts the order with these lines (order again).
  final List<OrderItem>? initialItems;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  /// Product index -> quantity, in the order products were added.
  final _cart = <int, int>{};
  late final TextEditingController _address;
  PaymentMethod _payment = PaymentMethod.cash;
  bool _saveAddress = false;
  bool _submitting = false;
  LatLng? _deliveryPin;

  /// The customer's explicit choice for refill items; null = default.
  ContainerOption? _containerOption;
  DateTime? _date;
  DateTime? _slotStart;

  StationSettings get _settings => StationSettingsService.instance.settings;

  /// GCash needs the station's QR code; without it the order is cash.
  bool get _gcashReady => GcashSettingsService.instance.settings.isReady;
  PaymentMethod get _effectivePayment =>
      _gcashReady ? _payment : PaymentMethod.cash;

  @override
  void initState() {
    super.initState();
    final profile = AppStore.instance.currentUserProfile;
    _address = TextEditingController(text: profile?.address ?? '');
    _payment = profile?.defaultPayment == 'gcash'
        ? PaymentMethod.gcash
        : PaymentMethod.cash;
    final initialItems = widget.initialItems;
    if (initialItems != null) {
      for (final item in initialItems) {
        if (item.productIndex >= 0) {
          _cart[item.productIndex] = item.quantity.clamp(1, _maxPerProduct);
        }
      }
    } else if (widget.initialProduct != null) {
      final index = ProductCatalog.indexOf(widget.initialProduct!);
      if (index >= 0) {
        _cart[index] = widget.initialQty.clamp(1, _maxPerProduct);
      }
    }
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  // ── Cart ───────────────────────────────────────────────────────────────

  bool _isAvailable(int index) =>
      index < _settings.products.length && _settings.products[index].isOffered;

  Product _product(int index) => ProductCatalog.at(index);

  int _price(int index) => index < _settings.products.length
      ? _settings.products[index].price
      : _product(index).price;

  ContainerMode _mode(int index) => index < _settings.products.length
      ? _settings.products[index].containerMode
      : OrderItem.defaultContainerModeFor(_product(index));

  /// Cart lines for products the station still offers.
  List<OrderItem> get _items => [
    for (final entry in _cart.entries)
      if (_isAvailable(entry.key))
        OrderItem(
          product: _product(entry.key).copyWith(price: _price(entry.key)),
          quantity: entry.value,
          unitPrice: _price(entry.key),
          containerMode: _mode(entry.key),
        ),
  ];

  int get _totalQty => _items.fold<int>(0, (total, item) => total + item.quantity);
  int get _refillQty => _items
      .where((item) => !item.sellsContainers)
      .fold<int>(0, (total, item) => total + item.quantity);
  int get _sellQty => _items
      .where((item) => item.sellsContainers)
      .fold<int>(0, (total, item) => total + item.quantity);
  int get _subtotal => _items.fold<int>(0, (total, item) => total + item.subtotal);
  int get _fee => _totalQty == 0
      ? 0
      : calculateDeliveryFee(
          quantity: _totalQty,
          deliveryFee: _settings.deliveryFee,
          freeDeliveryMinGallons: _settings.freeDeliveryMinGallons,
        );

  ContainerOption get _refillOption => resolveOrderContainerOption(
    refillQuantity: _refillQty,
    requested: _containerOption,
    heldContainers: AppStore.instance.myHeldContainers,
  );

  void _setQty(int index, int qty) {
    if (qty > 0 &&
        !_cart.containsKey(index) &&
        _items.length >= kMaxOrderLines) {
      showToast(
        context,
        'An order can have up to $kMaxOrderLines different products.',
      );
      return;
    }
    setState(() {
      if (qty <= 0) {
        _cart.remove(index);
      } else {
        _cart[index] = qty;
      }
    });
  }

  // ── Schedule ───────────────────────────────────────────────────────

  DeliveryScheduler _scheduler(DateTime now) =>
      DeliveryScheduler(settings: _settings, now: now);

  // ── Place order ────────────────────────────────────────────────────────

  Future<void> _placeOrder() async {
    if (_submitting) return;
    final items = _items;
    if (items.isEmpty) {
      showToast(context, 'Add at least one product.');
      return;
    }
    if (_address.text.trim().isEmpty) {
      showToast(context, 'Enter a delivery address.');
      return;
    }
    final scheduler = _scheduler(DateTime.now());
    final day = scheduler.effectiveDate(_date);
    final slot = day == null ? null : scheduler.effectiveSlot(day, _slotStart);
    if (day == null || slot == null) {
      showToast(
        context,
        'Choose a delivery date and time when the station is open.',
      );
      return;
    }
    setState(() => _submitting = true);
    final uid = AppStore.instance.currentUserProfile?.uid;
    if (_saveAddress && uid != null) {
      try {
        await AddressService.instance.add(
          uid: uid,
          label: 'Other',
          address: _address.text,
          latitude: _deliveryPin?.latitude,
          longitude: _deliveryPin?.longitude,
          makeDefault: true,
        );
      } catch (error) {
        if (!mounted) return;
        showToast(context, error.toString());
        setState(() => _submitting = false);
        return;
      }
    }
    if (!mounted) return;
    try {
      final order = await AppStore.instance.placeOrder(
        items: items,
        address: _address.text.trim(),
        schedule: scheduler.label(day, slot),
        payment: _effectivePayment,
        scheduledStart: slot.start,
        deliveryLat: _deliveryPin?.latitude,
        deliveryLng: _deliveryPin?.longitude,
        containerOption: _refillOption,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => order.payment == PaymentMethod.gcash
              ? GcashPaymentScreen(order: order, afterOrder: true)
              : OrderConfirmationScreen(order: order),
        ),
      );
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return brandedForm(
      context,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          AppStore.instance,
          StationSettingsService.instance,
          GcashSettingsService.instance,
        ]),
        builder: (context, _) => _buildScaffold(context),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final scheduler = _scheduler(DateTime.now());
    final items = _items;
    final day = scheduler.effectiveDate(_date);
    final slot = day == null ? null : scheduler.effectiveSlot(day, _slotStart);
    final canOrder = items.isNotEmpty && slot != null && !_submitting;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Place an order'),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SectionHeader('Products'),
          for (var i = 0; i < _settings.products.length; i++)
            if (_isAvailable(i))
              _ProductCard(
                product: _product(i),
                price: _price(i),
                includesContainer: _mode(i) == ContainerMode.sell,
                quantity: _cart[i] ?? 0,
                onChanged: (qty) => _setQty(i, qty),
              ),
          if (_refillQty > 0 || _sellQty > 0)
            _ContainerSection(
              refillQty: _refillQty,
              sellQty: _sellQty,
              option: _refillOption,
              held: AppStore.instance.myHeldContainers,
              onChanged: (option) => setState(() => _containerOption = option),
            ),
          const SectionHeader('Delivery address'),
          OrderAddressCard(
            controller: _address,
            pin: _deliveryPin,
            saveAddress: _saveAddress,
            onSaveChanged: (value) => setState(() => _saveAddress = value),
            onPinChanged: (pin) => setState(() => _deliveryPin = pin),
            onSavedAddress: (address) => setState(() {
              _address.text = address.address;
              _deliveryPin =
                  address.latitude != null && address.longitude != null
                  ? LatLng(address.latitude!, address.longitude!)
                  : null;
            }),
          ),
          const SectionHeader('Date and time'),
          DeliveryScheduleCard(
            scheduler: scheduler,
            day: day,
            selectedSlot: slot,
            onDayChanged: (d) => setState(() {
              _date = d;
              _slotStart = null;
            }),
            onSlotChanged: (s) => setState(() => _slotStart = s.start),
          ),
          const SectionHeader('Payment method'),
          ChoiceTile(
            title: 'Cash on delivery',
            icon: LucideIcons.banknote,
            selected: _effectivePayment == PaymentMethod.cash,
            onTap: () => setState(() => _payment = PaymentMethod.cash),
          ),
          ChoiceTile(
            title: 'GCash',
            subtitle: _gcashReady
                ? 'Scan the station\'s QR code after you order'
                : 'Not available yet',
            icon: LucideIcons.qrCode,
            selected: _effectivePayment == PaymentMethod.gcash,
            onTap: _gcashReady
                ? () => setState(() => _payment = PaymentMethod.gcash)
                : () => showToast(
                    context,
                    'The station has not set up GCash payments yet.',
                  ),
          ),
          const SectionHeader('Summary'),
          _SummaryCard(
            items: items,
            fee: _fee,
            subtotal: _subtotal,
            schedule: day == null || slot == null
                ? null
                : scheduler.label(day, slot),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      items.isEmpty
                          ? 'No products yet'
                          : '$_totalQty container${_totalQty == 1 ? '' : 's'}',
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
                    Text(
                      peso(_subtotal + _fee),
                      style: context.tTitle.copyWith(
                        fontSize: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: canOrder ? _placeOrder : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(160, 50),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Place order'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Product card with Add / quantity ─────────────────────────────────────────

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.price,
    required this.includesContainer,
    required this.quantity,
    required this.onChanged,
  });

  final Product product;
  final int price;
  final bool includesContainer;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final added = quantity > 0;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      color: added ? AppColors.primaryLight : AppColors.surface,
      borderColor: added ? AppColors.primary : AppColors.border,
      child: Row(
        children: [
          ProductImage(product: product, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name, style: context.tTitle),
                Text(
                  includesContainer
                      ? 'Includes a container to keep'
                      : product.description,
                  style: context.tBody.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  '${peso(price)} each',
                  style: context.tTitle.copyWith(
                    fontSize: 13,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (added)
            QtyStepper(
              value: quantity,
              min: 0,
              max: _maxPerProduct,
              onChanged: onChanged,
            )
          else
            OutlinedButton.icon(
              onPressed: () => onChanged(1),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Add'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Containers ───────────────────────────────────────────────────────────────

class _ContainerSection extends StatelessWidget {
  const _ContainerSection({
    required this.refillQty,
    required this.sellQty,
    required this.option,
    required this.held,
    required this.onChanged,
  });

  final int refillQty;
  final int sellQty;
  final ContainerOption option;
  final int held;
  final ValueChanged<ContainerOption> onChanged;

  @override
  Widget build(BuildContext context) {
    final empties = expectedEmpties(
      heldContainers: held,
      containersDelivered: refillQty,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Containers'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (refillQty > 0) ...[
                Text(
                  'For your $refillQty refill${refillQty == 1 ? '' : 's'}',
                  style: context.tBody.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _OptionButton(
                        label: 'Own container',
                        subtitle: "We'll fill yours",
                        icon: LucideIcons.droplet,
                        selected: option == ContainerOption.own,
                        onTap: () => onChanged(ContainerOption.own),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _OptionButton(
                        label: 'Station container',
                        subtitle: held > 0 ? 'You hold $held' : 'Borrow ours',
                        icon: LucideIcons.package,
                        selected: option == ContainerOption.borrow,
                        onTap: () => onChanged(ContainerOption.borrow),
                      ),
                    ),
                  ],
                ),
                if (option == ContainerOption.borrow && empties > 0)
                  _Note(
                    icon: LucideIcons.repeat,
                    text:
                        'We will collect $empties empty container${empties == 1 ? '' : 's'}.',
                  ),
              ],
              if (sellQty > 0)
                _Note(
                  icon: LucideIcons.packageCheck,
                  text:
                      'Includes $sellQty new container${sellQty == 1 ? '' : 's'} for you to keep.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.tBody.copyWith(
                fontSize: 12,
                color: AppColors.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: context.tTitle.copyWith(
                        fontSize: 13,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
                    ),
                    Text(subtitle, style: context.tBody.copyWith(fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Summary ──────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.items,
    required this.fee,
    required this.subtotal,
    required this.schedule,
  });

  final List<OrderItem> items;
  final int fee;
  final int subtotal;
  final String? schedule;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: strong
                  ? context.tTitle.copyWith(fontSize: 16)
                  : context.tBody,
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: strong
                  ? context.tTitle.copyWith(
                      fontSize: 20,
                      color: AppColors.primary,
                    )
                  : context.tTitle.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (items.isEmpty)
            Text('Add a product to see your total.', style: context.tBody)
          else ...[
            for (final item in items) row(item.label, peso(item.subtotal)),
            row('Delivery fee', fee == 0 ? 'Free' : peso(fee)),
            if (schedule != null) row('Delivery', schedule!),
            const Divider(height: 20),
            row('Total', peso(subtotal + fee), strong: true),
          ],
        ],
      ),
    );
  }
}
