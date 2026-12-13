import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/container_ledger.dart';
import '../../models/customer.dart';
import '../../models/order.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/store_stream_state.dart';

class GallonTrackingScreen extends StatelessWidget {
  const GallonTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Gallon tracking')),
      body: ListenableBuilder(
        listenable: Listenable.merge([store, StationSettingsService.instance]),
        builder: (context, _) {
          final overdueDays =
              StationSettingsService.instance.settings.containerOverdueDays;
          final now = DateTime.now();
          final holders = store.containerHolders(
            overdueDays: overdueDays,
            now: now,
          );
          bool overdue(Customer c) => isContainerOverdue(
            heldContainers: c.heldContainers,
            lastContainerAt: c.lastContainerAt,
            now: now,
            overdueDays: overdueDays,
          );
          final overdueCount = holders.where(overdue).length;
          final movements = _movements(store);

          return StoreStreamState(
            ready: store.customersReady && store.statsReady,
            error: store.customersError ?? store.statsError,
            onRetry: store.retryOrders,
            errorLabel: 'Could not load gallon records.',
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (!store.openingRecorded) const _SetupCard(),
                _TotalsCard(store: store),
                StatGrid(
                  cards: [
                    StatCard(
                      icon: LucideIcons.undo2,
                      label: 'Returned today',
                      value: '${store.containersReturnedToday}',
                    ),
                    StatCard(
                      icon: LucideIcons.triangleAlert,
                      label: 'Overdue customers',
                      value: '$overdueCount',
                    ),
                  ],
                ),
                SectionHeader(
                  'Holding containers',
                  action: 'Adjust',
                  onAction: () => showAdjustmentSheet(context),
                ),
                if (holders.isEmpty)
                  AppCard(
                    child: Text(
                      'No customers are holding station containers.',
                      style: context.tBody,
                    ),
                  ),
                for (final customer in holders)
                  _CustomerHolderCard(
                    customer: customer,
                    isOverdue: overdue(customer),
                    onAdjust: () =>
                        showAdjustmentSheet(context, customer: customer),
                  ),
                SectionHeader(
                  'Recent movements',
                  action: movements.length > 8 ? 'See all' : null,
                  onAction: movements.length > 8
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const _AllMovementsScreen(),
                          ),
                        )
                      : null,
                ),
                if (movements.isEmpty)
                  AppCard(
                    child: Text(
                      'No container movements recorded yet.',
                      style: context.tBody,
                    ),
                  ),
                for (final movement in movements.take(8))
                  _MovementRow(movement: movement),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Movement history ─────────────────────────────────────────────────────────

/// A delivery or an adjustment, as one row in the history.
class _Movement {
  const _Movement({
    required this.at,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.delta,
  });

  final DateTime at;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  /// Shown on the right: change to containers with customers or in stock.
  final String delta;
}

String _signed(int value) => value > 0 ? '+$value' : '$value';

List<_Movement> _movements(AppStore store) {
  final result = <_Movement>[];
  for (final order in store.orders) {
    final proof = order.proof;
    if (order.isPickup &&
        order.status == OrderStatus.delivered &&
        proof?.heldDelta != null) {
      final back = -proof!.heldDelta!;
      result.add(
        _Movement(
          at: proof.deliveredAt,
          icon: LucideIcons.packageOpen,
          color: AppColors.success,
          title: 'Pickup: $back back from ${order.customerName}',
          subtitle: 'Order ${order.id}',
          delta: 'held ${_signed(proof.heldDelta!)}',
        ),
      );
      continue;
    }
    // Deliveries before tracking have no recorded effect.
    if (order.status != OrderStatus.delivered ||
        proof?.heldDelta == null ||
        order.containerOption == null) {
      continue;
    }
    final sold = proof!.soldDelta ?? 0;
    if (sold > 0) {
      result.add(
        _Movement(
          at: proof.deliveredAt,
          icon: LucideIcons.shoppingCart,
          color: AppColors.primaryDark,
          title: 'Sold $sold to ${order.customerName}',
          subtitle: 'Order ${order.id}',
          delta: 'stock ${_signed(-sold)}',
        ),
      );
    }
    // Swaps of station containers (own containers move nothing).
    if (order.containerOption == ContainerOption.borrow &&
        order.refillQuantity > 0) {
      final delivered = proof.containersDelivered ?? order.refillQuantity;
      final empties = proof.emptiesCollected ?? 0;
      result.add(
        _Movement(
          at: proof.deliveredAt,
          icon: LucideIcons.arrowLeftRight,
          color: AppColors.primary,
          title: '${order.customerName}: $delivered out, $empties back',
          subtitle: 'Order ${order.id}',
          delta: 'held ${_signed(proof.heldDelta!)}',
        ),
      );
    }
  }
  for (final adjustment in store.containerAdjustments) {
    final (icon, color) = switch (adjustment.type) {
      ContainerAdjustmentType.opening => (
        LucideIcons.packageOpen,
        AppColors.primary,
      ),
      ContainerAdjustmentType.purchase => (
        LucideIcons.packagePlus,
        AppColors.success,
      ),
      ContainerAdjustmentType.loss || ContainerAdjustmentType.damage => (
        LucideIcons.packageMinus,
        AppColors.error,
      ),
      ContainerAdjustmentType.customerReturn => (
        LucideIcons.undo2,
        AppColors.primaryDark,
      ),
      ContainerAdjustmentType.correction => (
        LucideIcons.settings2,
        AppColors.textSecondary,
      ),
    };
    final who = adjustment.customerName?.isNotEmpty == true
        ? ' · ${adjustment.customerName}'
        : '';
    result.add(
      _Movement(
        at: adjustment.createdAt ?? DateTime.now(),
        icon: icon,
        color: color,
        title: '${adjustment.type.label} · ${adjustment.quantity}$who',
        subtitle: adjustment.reason,
        delta: adjustment.heldDelta != 0
            ? 'held ${_signed(adjustment.heldDelta)}'
            : 'total ${_signed(adjustment.totalDelta)}',
      ),
    );
  }
  result.sort((a, b) => b.at.compareTo(a.at));
  return result;
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.movement});
  final _Movement movement;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: movement.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(movement.icon, size: 18, color: movement.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(movement.title, style: context.tTitle.copyWith(fontSize: 13)),
                Text(
                  '${relativeTime(movement.at)} · ${movement.subtitle}',
                  style: context.tBody.copyWith(fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            movement.delta,
            style: context.tTitle.copyWith(fontSize: 12, color: movement.color),
          ),
        ],
      ),
    );
  }
}

class _AllMovementsScreen extends StatelessWidget {
  const _AllMovementsScreen();

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('All movements')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final movements = _movements(store);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final movement in movements) _MovementRow(movement: movement),
            ],
          );
        },
      ),
    );
  }
}

// ── Totals ───────────────────────────────────────────────────────────────────

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final total = store.totalContainers;
    final withCustomers = store.withCustomers;
    final available = store.availableContainers;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total containers', style: context.tBody),
          Text('$total', style: context.tHeading),
          const SizedBox(height: 12),
          if (total > 0 && withCustomers >= 0 && available >= 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    if (withCustomers > 0)
                      Expanded(
                        flex: withCustomers,
                        child: Container(color: AppColors.primary),
                      ),
                    if (available > 0)
                      Expanded(
                        flex: available,
                        child: Container(color: const Color(0xFFBFE3F5)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Legend(AppColors.primary, 'With customers $withCustomers'),
              _Legend(const Color(0xFFBFE3F5), 'Available $available'),
            ],
          ),
          if (available < 0) ...[
            const SizedBox(height: 8),
            Text(
              'More containers are out than the station owns. '
              'Record a purchase or a correction.',
              style: context.tBody.copyWith(
                fontSize: 12,
                color: AppColors.errorText,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pill('Sold', '${store.soldTotal}', AppColors.primaryDark),
              _Pill('Lost / damaged', '${store.lostTotal}', AppColors.error),
            ],
          ),
        ],
      ),
    );
  }
}

// ── One-time opening balance ─────────────────────────────────────────────────

class _SetupCard extends StatelessWidget {
  const _SetupCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.primaryLight,
      borderColor: AppColors.primary.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Set up container tracking', style: context.tTitle),
          const SizedBox(height: 4),
          Text(
            'Count the containers the station owns, including the ones '
            'customers hold. This is recorded once as the opening balance.',
            style: context.tBody.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (_) => const _OpeningSheet(),
            ),
            child: const Text('Record opening balance'),
          ),
        ],
      ),
    );
  }
}

class _OpeningSheet extends StatefulWidget {
  const _OpeningSheet();

  @override
  State<_OpeningSheet> createState() => _OpeningSheetState();
}

class _OpeningSheetState extends State<_OpeningSheet> {
  late final _total = TextEditingController(
    text: AppStore.instance.totalContainers > 0
        ? '${AppStore.instance.totalContainers}'
        : '',
  );
  final _reason = TextEditingController(text: 'Opening count');
  bool _saving = false;

  /// Starting count per customer, filled from what is stored now (or the
  /// old `gallons` value). The owner corrects these to what each customer
  /// really has at home.
  late final Map<String, int> _held = {
    for (final customer in AppStore.instance.customers)
      if (customer.id.isNotEmpty) customer.id: customer.heldContainers,
  };

  int get _heldByCustomers => _held.values.fold<int>(0, (a, b) => a + b);

  @override
  void dispose() {
    _total.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final total = int.tryParse(_total.text.trim());
    if (total == null || total < 1) {
      showToast(context, 'Enter how many containers the station owns.');
      return;
    }
    if (total < _heldByCustomers) {
      showToast(
        context,
        'The total must include the $_heldByCustomers containers customers hold.',
      );
      return;
    }
    if (_reason.text.trim().isEmpty) {
      showToast(context, 'Enter a reason.');
      return;
    }
    setState(() => _saving = true);
    try {
      await AppStore.instance.recordOpeningBalance(
        totalContainers: total,
        reason: _reason.text,
        customerHeld: Map.of(_held),
      );
      if (!mounted) return;
      showToast(context, 'Opening balance recorded.');
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = [
      ...AppStore.instance.customers.where((c) => _held.containsKey(c.id)),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return _SheetFrame(
      title: 'Opening balance',
      saving: _saving,
      onSave: _save,
      saveLabel: 'Record opening balance',
      children: [
        TextField(
          controller: _total,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Containers the station owns',
            helperText: 'Include the ones customers have at home',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Held by customers: $_heldByCustomers',
                style: context.tTitle,
              ),
            ),
            if (customers.isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  for (final id in _held.keys) {
                    _held[id] = 0;
                  }
                }),
                child: const Text('Set all to 0'),
              ),
          ],
        ),
        Text(
          'Set how many station containers each customer has now. Not sure? '
          'Use 0. The empties the rider collects show the real count, and '
          'Adjust → Correction fixes it later.',
          style: context.tBody.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (customers.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('No customers yet.', style: context.tBody),
          )
        else
          for (final customer in customers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      customer.name.isEmpty ? 'Unnamed customer' : customer.name,
                      style: context.tBody.copyWith(
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  QtyStepper(
                    value: _held[customer.id] ?? 0,
                    min: 0,
                    max: 99,
                    onChanged: (value) =>
                        setState(() => _held[customer.id] = value),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          decoration: const InputDecoration(
            labelText: 'Reason (required)',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}

// ── Holder card ──────────────────────────────────────────────────────────────

class _CustomerHolderCard extends StatelessWidget {
  const _CustomerHolderCard({
    required this.customer,
    required this.isOverdue,
    required this.onAdjust,
  });

  final Customer customer;
  final bool isOverdue;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    final last = customer.lastContainerAt;
    final held = customer.heldContainers;
    return AppCard(
      color: isOverdue
          ? AppColors.warning.withValues(alpha: 0.08)
          : AppColors.surface,
      borderColor: isOverdue
          ? AppColors.warning.withValues(alpha: 0.4)
          : AppColors.border,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(customer.name, style: context.tTitle),
                Text(
                  'Holds $held container${held == 1 ? '' : 's'}',
                  style: context.tBody,
                ),
                Text(
                  last == null
                      ? 'No movement on record'
                      : 'Last movement ${relativeTime(last)}',
                  style: context.tBody.copyWith(
                    fontSize: 11,
                    color: isOverdue ? const Color(0xFF92400E) : null,
                    fontWeight: isOverdue ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onAdjust,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              minimumSize: const Size(0, 34),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Adjust'),
          ),
        ],
      ),
    );
  }
}

// ── Adjustment sheet ─────────────────────────────────────────────────────────

Future<void> showAdjustmentSheet(BuildContext context, {Customer? customer}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AdjustmentSheet(preselectedCustomer: customer),
    );

class _AdjustmentSheet extends StatefulWidget {
  const _AdjustmentSheet({this.preselectedCustomer});
  final Customer? preselectedCustomer;

  @override
  State<_AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends State<_AdjustmentSheet> {
  static const _types = [
    ContainerAdjustmentType.customerReturn,
    ContainerAdjustmentType.loss,
    ContainerAdjustmentType.damage,
    ContainerAdjustmentType.purchase,
    ContainerAdjustmentType.correction,
  ];

  late ContainerAdjustmentType _type = widget.preselectedCustomer == null
      ? ContainerAdjustmentType.purchase
      : ContainerAdjustmentType.customerReturn;
  final _quantity = TextEditingController(text: '1');
  final _reason = TextEditingController();
  bool _increase = true;
  late String? _customerId = widget.preselectedCustomer?.id;
  bool _saving = false;

  List<Customer> get _choices {
    final customers = AppStore.instance.customers;
    // Loss, damage, return and "remove" corrections need held containers.
    final needsHeld =
        _type.requiresCustomer ||
        (_type == ContainerAdjustmentType.correction && !_increase);
    return needsHeld
        ? customers.where((c) => c.heldContainers > 0).toList()
        : customers;
  }

  @override
  void dispose() {
    _quantity.dispose();
    _reason.dispose();
    super.dispose();
  }

  String get _effectHint => switch (_type) {
    ContainerAdjustmentType.purchase => 'Adds to the station total.',
    ContainerAdjustmentType.loss || ContainerAdjustmentType.damage =>
      'Removes from what the customer holds and from the station total.',
    ContainerAdjustmentType.customerReturn =>
      'Back in stock: removes from what the customer holds.',
    ContainerAdjustmentType.correction =>
      _customerId == null
          ? 'Changes the station total (no customer selected).'
          : 'Changes what the selected customer holds.',
    ContainerAdjustmentType.opening => '',
  };

  Future<void> _save() async {
    if (_saving) return;
    final quantity = int.tryParse(_quantity.text.trim());
    if (quantity == null || quantity < 1) {
      showToast(context, 'Enter a quantity of at least 1.');
      return;
    }
    if (_type.requiresCustomer && _customerId == null) {
      showToast(context, 'Select the customer for this adjustment.');
      return;
    }
    if (_reason.text.trim().isEmpty) {
      showToast(context, 'Enter a reason for this adjustment.');
      return;
    }
    setState(() => _saving = true);
    try {
      await AppStore.instance.recordContainerAdjustment(
        type: _type,
        quantity: quantity,
        reason: _reason.text,
        customerId: _type.allowsCustomer ? _customerId : null,
        increase: _increase,
      );
      if (!mounted) return;
      showToast(context, 'Adjustment saved.');
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final choices = _choices;
    final selected = choices.any((c) => c.id == _customerId)
        ? _customerId
        : null;
    return _SheetFrame(
      title: 'Record adjustment',
      saving: _saving,
      onSave: _save,
      saveLabel: 'Save adjustment',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in _types)
              ChoiceChip(
                label: Text(type.label),
                selected: _type == type,
                onSelected: (_) => setState(() => _type = type),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(_effectHint, style: context.tBody.copyWith(fontSize: 12)),
        const SizedBox(height: 12),
        if (_type == ContainerAdjustmentType.correction) ...[
          Row(
            children: [
              ChoiceChip(
                label: const Text('Add'),
                selected: _increase,
                onSelected: (_) => setState(() => _increase = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Remove'),
                selected: !_increase,
                onSelected: (_) => setState(() => _increase = false),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (_type.allowsCustomer) ...[
          DropdownButtonFormField<String?>(
            key: ValueKey('$_type-$_increase'),
            initialValue: selected,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _type.requiresCustomer
                  ? 'Customer'
                  : 'Customer (optional)',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              if (!_type.requiresCustomer)
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No customer: station stock'),
                ),
              for (final customer in choices)
                DropdownMenuItem<String?>(
                  value: customer.id,
                  child: Text(
                    '${customer.name} (holds ${customer.heldContainers})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => _customerId = value),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _quantity,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Quantity',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Reason (required)',
            border: OutlineInputBorder(),
            hintText: 'e.g. Customer confirmed they lost one container',
          ),
        ),
      ],
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────────

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.children,
    required this.saving,
    required this.onSave,
    required this.saveLabel,
  });

  final String title;
  final List<Widget> children;
  final bool saving;
  final VoidCallback onSave;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: context.tBig.copyWith(fontSize: 18)),
              ),
              IconButton(
                icon: const Icon(LucideIcons.x),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: saving ? null : onSave,
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(saveLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: context.tBody.copyWith(fontSize: 12)),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: context.tBody.copyWith(
          fontSize: 12,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
