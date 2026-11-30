import 'package:material_ui/material_ui.dart';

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
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search by name or phone',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 16),
            if (customers.isEmpty)
              AppCard(child: Text('No customers found.', style: context.tBody)),
            for (final customer in customers) _CustomerCard(customer: customer),
          ],
          ),
        );
      },
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CustomerDetailScreen(customer: customer),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              InitialsAvatar(customer.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: context.tTitle.copyWith(fontSize: 15),
                    ),
                    Text(
                      '${customer.phone} · ${customer.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tBody,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.dotInactive,
              ),
            ],
          ),
          const Divider(height: 24, color: AppColors.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Mini('Orders', '${customer.orders}'),
              _Mini(
                'Balance',
                peso(customer.balance),
                warn: customer.balance > 0,
              ),
              _Mini('Gallons held', '${customer.gallons}'),
            ],
          ),
        ],
      ),
    );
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
          style: context.tTitle.copyWith(
            fontSize: 15,
            color: warn ? const Color(0xFFB45309) : AppColors.textPrimary,
          ),
        ),
        Text(label, style: context.tBody.copyWith(fontSize: 12)),
      ],
    );
  }
}
