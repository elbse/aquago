import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../core/utils/notification_dialog.dart';
import '../../models/container_ledger.dart';
import '../../models/product.dart';
import '../../models/settings_validators.dart';
import '../../models/station_settings.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/product_image.dart';

/// Owner screen for what customers can order: each product's price, whether
/// it is offered, and whether the container is refilled or sold with it.
/// The owner can also add products and archive the ones they stop selling.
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

  String _encode(List<StationProduct> products) =>
      jsonEncode([for (final product in products) product.toJson()]);

  bool get _dirty => _encode([
    for (var i = 0; i < _products.length; i++)
      _products[i].copyWith(price: _priceAt(i) ?? -1),
  ]) != _encode(_saved);

  int get _activeCount => _products.where((p) => !p.archived).length;

  void _update(int i, {bool? available, ContainerMode? mode}) {
    setState(() {
      _products[i] = _products[i].copyWith(
        available: available,
        containerMode: mode,
      );
    });
  }

  Future<void> _archive(int i) async {
    final name = _products[i].toProduct(i).name;
    if (_activeCount <= 1) {
      showNotification(
        context,
        'Add another product first. The station needs at least one.',
        title: 'Cannot archive $name',
      );
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: 'Archive $name?',
      message:
          'Customers can no longer order it. Past orders still show it, and '
          'you can restore it later.',
      confirmLabel: 'Archive',
      tone: DialogTone.error,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _errors.remove(i);
      _products[i] = _products[i].copyWith(archived: true);
    });
  }

  void _restore(int i) => setState(() {
    _products[i] = _products[i].copyWith(archived: false);
  });

  Future<void> _add() async {
    final product = await showModalBottomSheet<StationProduct>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddProductSheet(),
    );
    if (product == null || !mounted) return;
    setState(() {
      _products.add(product);
      _controllers.add(TextEditingController(text: product.price.toString()));
    });
    showToast(context, '${product.name} added. Tap Save to publish it.');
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
      next.add(_products[i].copyWith(price: price));
    }
    if (_errors.isNotEmpty) {
      setState(() {});
      return;
    }
    if (next.every((product) => !product.isOffered)) {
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
        'Customers see the changes on their next order.',
        title: 'Products saved',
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
                      for (var i = 0; i < _products.length; i++)
                        if (!_products[i].archived)
                          _ProductEditor(
                            product: _products[i].toProduct(i),
                            settings: _products[i],
                            controller: _controllers[i],
                            error: _errors[i],
                            onPriceChanged: () =>
                                setState(() => _errors.remove(i)),
                            onAvailableChanged: (value) =>
                                _update(i, available: value),
                            onModeChanged: (mode) => _update(i, mode: mode),
                            onArchive: () => _archive(i),
                          ),
                      _AddProductButton(
                        full: _products.length >= kMaxProducts,
                        onAdd: _add,
                      ),
                      if (_products.any((p) => p.archived)) ...[
                        const SizedBox(height: 24),
                        Text('Archived products', style: context.tTitle),
                        const SizedBox(height: 4),
                        Text(
                          'Hidden from customers. Past orders still show them.',
                          style: context.tBody.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < _products.length; i++)
                          if (_products[i].archived)
                            _ArchivedProductRow(
                              product: _products[i].toProduct(i),
                              onRestore: () => _restore(i),
                            ),
                      ],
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
          line(
            LucideIcons.archive,
            'Archive: stop selling a product for good. Past orders keep it.',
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
    required this.onArchive,
  });

  final Product product;
  final StationProduct settings;
  final TextEditingController controller;
  final String? error;
  final VoidCallback onPriceChanged;
  final ValueChanged<bool> onAvailableChanged;
  final ValueChanged<ContainerMode> onModeChanged;
  final VoidCallback onArchive;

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
              ProductImage(product: product, size: 56, dimmed: !offered),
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
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onArchive,
              icon: const Icon(LucideIcons.archive, size: 16),
              label: const Text('Archive'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddProductButton extends StatelessWidget {
  const _AddProductButton({required this.full, required this.onAdd});

  final bool full;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: full ? null : onAdd,
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text('Add product'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
        ),
        if (full)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'The station can have up to $kMaxProducts products, archived '
              'ones included.',
              style: context.tBody.copyWith(fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _ArchivedProductRow extends StatelessWidget {
  const _ArchivedProductRow({required this.product, required this.onRestore});

  final Product product;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ProductImage(product: product, size: 44, dimmed: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name, style: context.tTitle.copyWith(fontSize: 14)),
                Text(
                  peso(product.price),
                  style: context.tBody.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onRestore,
            icon: const Icon(LucideIcons.archiveRestore, size: 16),
            label: const Text('Restore'),
          ),
        ],
      ),
    );
  }
}

/// Collects a new product's photo, name, description, price and container
/// setting. Returns the product, or null when cancelled.
class _AddProductSheet extends StatefulWidget {
  const _AddProductSheet();

  @override
  State<_AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends State<_AddProductSheet> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _picker = ImagePicker();
  ContainerMode _mode = ContainerMode.refill;
  Uint8List? _photo;
  String? _nameError;
  String? _priceError;
  String? _photoError;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        if (bytes.length > kMaxProductPhotoBytes) {
          _photoError = 'This photo is too large. Choose a smaller one.';
        } else {
          _photo = bytes;
          _photoError = null;
        }
      });
    } on PlatformException {
      setState(() => _photoError = 'Could not open your photos.');
    }
  }

  void _submit() {
    final name = _name.text.trim();
    final price = int.tryParse(_price.text.trim());
    setState(() {
      _nameError = name.isEmpty ? 'Enter a product name' : null;
      _priceError = price == null || !isValidPrice(price)
          ? 'Enter a price from ₱1 to ₱10,000'
          : null;
    });
    if (_nameError != null || _priceError != null) return;
    Navigator.of(context).pop(
      StationProduct(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        description: _description.text.trim(),
        price: price!,
        available: true,
        containerMode: _mode,
        photo: _photo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = Product(
      name: _name.text.trim().isEmpty ? 'New product' : _name.text.trim(),
      description: '',
      price: 0,
      icon: LucideIcons.droplet,
      photo: _photo,
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Add product', style: context.tTitle.copyWith(fontSize: 18)),
              const SizedBox(height: 16),
              Row(
                children: [
                  ProductImage(product: preview, size: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(LucideIcons.imagePlus, size: 18),
                          label: Text(
                            _photo == null ? 'Add photo' : 'Change photo',
                          ),
                        ),
                        Text(
                          _photoError ?? 'Optional. Customers see it when ordering.',
                          style: context.tBody.copyWith(
                            fontSize: 12,
                            color: _photoError == null
                                ? AppColors.textSecondary
                                : AppColors.errorText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const FormSectionLabel('Name'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                onChanged: (_) => setState(() => _nameError = null),
                decoration: InputDecoration(
                  hintText: 'For example, 3-gallon slim refill',
                  errorText: _nameError,
                ),
              ),
              const SizedBox(height: 12),
              const FormSectionLabel('Description'),
              TextField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                decoration: const InputDecoration(hintText: 'Optional'),
              ),
              const SizedBox(height: 12),
              const FormSectionLabel('Price'),
              TextField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                onChanged: (_) => setState(() => _priceError = null),
                decoration: InputDecoration(
                  prefixText: '₱ ',
                  suffixText: 'each',
                  errorText: _priceError,
                ),
              ),
              const SizedBox(height: 12),
              const FormSectionLabel('Container'),
              _ModeOption(
                icon: LucideIcons.droplet,
                title: 'Water only (refill)',
                description: 'The customer uses their own or a station container.',
                selected: _mode == ContainerMode.refill,
                onTap: () => setState(() => _mode = ContainerMode.refill),
              ),
              const SizedBox(height: 8),
              _ModeOption(
                icon: LucideIcons.packagePlus,
                title: 'Includes a new container',
                description: 'The customer keeps the container.',
                selected: _mode == ContainerMode.sell,
                onTap: () => setState(() => _mode = ContainerMode.sell),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Add product'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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
