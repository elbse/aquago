import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/notification_dialog.dart';
import '../../models/container_ledger.dart';
import '../../models/product.dart';
import '../../models/settings_validators.dart';
import '../../models/station_settings.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dialog.dart';

/// Owner screen for what customers can order: each product's price, whether
/// it is offered, and whether the container is refilled or sold with it.
class ProductPricingScreen extends StatefulWidget {
  const ProductPricingScreen({super.key});
  @override
  State<ProductPricingScreen> createState() => _ProductPricingScreenState();
}

class _ProductPricingScreenState extends State<ProductPricingScreen> {
  List<StationProduct> _products = const [];
  final _controllers = <TextEditingController>[];
  final _errors = <int, String>{};
  bool _initialized = false;
  bool _saving = false;
  bool _leaving = false;

  List<StationProduct> get _saved =>
      StationSettingsService.instance.settings.products;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _load() {
    _products = List<StationProduct>.from(_saved);
    for (final controller in _controllers) {
      controller.dispose();
    }
    _controllers
      ..clear()
      ..addAll([
        for (final product in _products)
          TextEditingController(text: product.price.toString()),
      ]);
    _errors.clear();
  }

  int? _priceAt(int i) => int.tryParse(_controllers[i].text.trim());

  bool get _dirty {
    final saved = _saved;
    for (var i = 0; i < _products.length; i++) {
      if (i >= saved.length) return true;
      if (_products[i].available != saved[i].available ||
          _products[i].containerMode != saved[i].containerMode ||
          _priceAt(i) != saved[i].price) {
        return true;
      }
    }
    return false;
  }

  void _update(int i, {bool? available, ContainerMode? mode}) {
    setState(() {
      _products[i] = StationProduct(
        price: _products[i].price,
        available: available ?? _products[i].available,
        containerMode: mode ?? _products[i].containerMode,
      );
    });
  }

  Future<void> _save() async {
    final next = <StationProduct>[];
    _errors.clear();
    for (var i = 0; i < _products.length; i++) {
      final price = _priceAt(i);
      if (price == null || !isValidPrice(price)) {
        _errors[i] = 'Enter a price from ₱1 to ₱10,000';
        continue;
      }
      next.add(
        StationProduct(
          price: price,
          available: _products[i].available,
          containerMode: _products[i].containerMode,
        ),
      );
    }
    if (_errors.isNotEmpty) {
      setState(() {});
      return;
    }
    if (next.every((product) => !product.available)) {
      final ok = await showConfirmDialog(
        context,
        title: 'Hide every product?',
        message:
            'Customers will not be able to place any order until you turn a '
            'product back on.',
        confirmLabel: 'Save anyway',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final service = StationSettingsService.instance;
      await service.save(service.settings.copyWith(products: next));
      if (!mounted) return;
      showNotification(
        context,
        'Customers see the new prices on their next order.',
        title: 'Product pricing saved',
        tone: DialogTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      showNotification(context, error.toString(), title: 'Could not save');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _discard() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Discard changes?',
      message: 'Your edits to prices and products will be lost.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      tone: DialogTone.error,
      destructive: true,
    );
    if (ok && mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: StationSettingsService.instance,
      builder: (context, _) {
        final service = StationSettingsService.instance;
        if (!_initialized && !service.loading) {
          _load();
          _initialized = true;
        }
        final dirty = _initialized && _dirty;
        return PopScope(
          canPop: !dirty || _saving || _leaving,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final leave = await showConfirmDialog(
              context,
              title: 'Leave without saving?',
              message: 'Your edits to prices and products will be lost.',
              confirmLabel: 'Leave',
              cancelLabel: 'Keep editing',
              tone: DialogTone.error,
              destructive: true,
            );
            if (!leave || !context.mounted) return;
            setState(() => _leaving = true);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) Navigator.of(context).pop();
            });
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: const Text('Product pricing'),
              backgroundColor: AppColors.background,
              surfaceTintColor: Colors.transparent,
            ),
            body: !_initialized
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      const _IntroCard(),
                      const SizedBox(height: 16),
                      for (var i = 0; i < kProducts.length && i < _products.length; i++)
                        _ProductEditor(
                          product: kProducts[i],
                          settings: _products[i],
                          controller: _controllers[i],
                          error: _errors[i],
                          onPriceChanged: () => setState(() => _errors.remove(i)),
                          onAvailableChanged: (value) =>
                              _update(i, available: value),
                          onModeChanged: (mode) => _update(i, mode: mode),
                        ),
                    ],
                  ),
            bottomNavigationBar: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: dirty
                  ? _SaveBar(
                      key: const ValueKey('save'),
                      saving: _saving,
                      onDiscard: _discard,
                      onSave: _save,
                    )
                  : const SizedBox.shrink(key: ValueKey('none')),
            ),
          ),
        );
      },
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.tBody.copyWith(
                fontSize: 12.5,
                color: AppColors.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFE3F5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What customers can order',
            style: context.tTitle.copyWith(color: AppColors.primaryDark),
          ),
          line(LucideIcons.tag, 'Price: what customers pay for each one.'),
          line(
            LucideIcons.eye,
            'Offered: turn off to hide a product (for example, out of stock).',
          ),
          line(
            LucideIcons.package,
            'Container: whether the customer keeps a new container or only '
            'gets water.',
          ),
        ],
      ),
    );
  }
}

class _ProductEditor extends StatelessWidget {
  const _ProductEditor({
    required this.product,
    required this.settings,
    required this.controller,
    required this.error,
    required this.onPriceChanged,
    required this.onAvailableChanged,
    required this.onModeChanged,
  });

  final Product product;
  final StationProduct settings;
  final TextEditingController controller;
  final String? error;
  final VoidCallback onPriceChanged;
  final ValueChanged<bool> onAvailableChanged;
  final ValueChanged<ContainerMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final offered = settings.available;
    final price = int.tryParse(controller.text.trim());
    return AppCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: offered ? AppColors.primaryLight : AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  product.icon,
                  color: offered ? AppColors.primary : AppColors.dotInactive,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: context.tTitle),
                    Text(
                      product.description,
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  Switch(value: offered, onChanged: onAvailableChanged),
                  Text(
                    offered ? 'Offered' : 'Hidden',
                    style: context.tBody.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: offered ? AppColors.success : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!offered)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.eyeOff,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Hidden from customers. They can't order it until you "
                      'turn it on.',
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: offered ? 1 : 0.55,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                const FormSectionLabel('Price'),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  onChanged: (_) => onPriceChanged(),
                  style: context.tTitle.copyWith(fontSize: 18),
                  decoration: InputDecoration(
                    prefixText: '₱ ',
                    prefixStyle: context.tTitle.copyWith(
                      fontSize: 18,
                      color: AppColors.textSecondary,
                    ),
                    suffixText: 'each',
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.background,
                    errorText: error,
                    helperText: error == null && price != null && price > 0
                        ? 'Customers pay ${peso(price)} for each one'
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const FormSectionLabel('Container'),
                _ModeOption(
                  icon: LucideIcons.droplet,
                  title: 'Water only (refill)',
                  description:
                      'The customer uses their own container, or borrows a '
                      'station container and returns it later.',
                  selected: settings.containerMode == ContainerMode.refill,
                  onTap: () => onModeChanged(ContainerMode.refill),
                ),
                const SizedBox(height: 8),
                _ModeOption(
                  icon: LucideIcons.packagePlus,
                  title: 'Includes a new container',
                  description:
                      'The customer keeps the container. It is counted as sold '
                      'in Gallon tracking.',
                  selected: settings.containerMode == ContainerMode.sell,
                  onTap: () => onModeChanged(ContainerMode.sell),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected ? LucideIcons.circleDot : LucideIcons.circle,
                size: 20,
                color: selected ? AppColors.primary : AppColors.dotInactive,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          icon,
                          size: 15,
                          color: selected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            title,
                            style: context.tTitle.copyWith(
                              fontSize: 14,
                              color: selected
                                  ? AppColors.primaryDark
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: context.tBody.copyWith(fontSize: 12),
                    ),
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

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    super.key,
    required this.saving,
    required this.onDiscard,
    required this.onSave,
  });

  final bool saving;
  final VoidCallback onDiscard;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.pencil, size: 16, color: AppColors.warning),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Unsaved changes',
                style: context.tBody.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: saving ? null : onDiscard,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
              ),
              child: const Text('Discard'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: saving ? null : onSave,
              style: FilledButton.styleFrom(minimumSize: const Size(110, 46)),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
