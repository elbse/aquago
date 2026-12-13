import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/customer.dart';
import '../../widgets/app_card.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/store_stream_state.dart';
import 'customer_detail_screen.dart';

class CustomerManagementScreen extends StatefulWidget {
  const CustomerManagementScreen({super.key});

  @override
  State<CustomerManagementScreen> createState() =>
      _CustomerManagementScreenState();
}

class _CustomerManagementScreenState extends State<CustomerManagementScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final q = _query.toLowerCase();
        final customers = store.customers
            .where(
              (c) =>
                  c.name.toLowerCase().contains(q) ||
                  c.phone.replaceAll(' ', '').contains(q.replaceAll(' ', '')),
            )
            .toList();

        return StoreStreamState(
          ready: store.customersReady,
          error: store.customersError,
          onRetry: store.retryOrders,
          errorLabel: 'Could not load customers.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const PageTitle('Customers'),
              _SearchField(onChanged: (v) => setState(() => _query = v)),
              const SizedBox(height: 18),
              if (customers.isEmpty) const _EmptyState(),
              for (final customer in customers)
                _CustomerCard(customer: customer),
            ],
          ),
        );
      },
    );
  }
}

/// Soft, borderless pill search field with a primary-colored focus line.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: color, width: width),
        );

    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search by name or phone',
        prefixIcon: const Icon(LucideIcons.search, size: 20),
        filled: true,
        fillColor: AppColors.primary.withAlpha(14),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: border(Colors.transparent),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(AppColors.primary, 1.5),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.search,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(height: 12),
            Text('No customers found.', style: context.tBody),
          ],
        ),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final hasPhone = customer.phone.trim().isNotEmpty;
    final hasAddress = customer.address.trim().isNotEmpty;

    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CustomerDetailScreen(customer: customer),
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InitialsAvatar(customer.name, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tTitle.copyWith(fontSize: 16),
                    ),
                    if (hasPhone) ...[
                      const SizedBox(height: 4),
                      _InfoLine(icon: LucideIcons.phone, text: customer.phone),
                    ],
                    if (hasAddress) ...[
                      const SizedBox(height: 2),
                      _InfoLine(
                        icon: LucideIcons.mapPin,
                        text: customer.address,
                      ),
                    ],
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 20,
                  color: AppColors.dotInactive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(child: _Mini('Orders', '${customer.orders}')),
                const _StatDivider(),
                Expanded(
                  child: _Mini(
                    'Balance',
                    peso(customer.balance),
                    warn: customer.balance > 0,
                  ),
                ),
                const _StatDivider(),
                Expanded(child: _Mini('Containers held', '${customer.heldContainers}')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: AppColors.dotInactive),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tBody.copyWith(fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, color: AppColors.border);
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.value, {this.warn = false});

  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tTitle.copyWith(
            fontSize: 15,
            color: warn ? const Color(0xFFB45309) : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: context.tBody.copyWith(fontSize: 12)),
      ],
    );
  }
}