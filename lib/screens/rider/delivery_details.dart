import 'package:material_ui/material_ui.dart';

import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/order_lifecycle.dart';
import '../../widgets/app_card.dart';
import '../../widgets/status_chip.dart';
import 'proof_of_delivery_screen.dart';

class DeliveryDetails extends StatefulWidget {
  const DeliveryDetails({super.key, required this.order});

  final Order order;

  @override
  State<DeliveryDetails> createState() => _DeliveryDetailsState();
}

class _DeliveryDetailsState extends State<DeliveryDetails> {
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final order = widget.order;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final user = store.currentUserProfile;
        final allowed = user == null
            ? const <OrderStatus>[]
            : OrderLifecycle.allowedNext(order: order, user: user);
        final canStartDelivery = allowed.contains(OrderStatus.outForDelivery);
        final canCompleteDelivery = allowed.contains(OrderStatus.delivered);

        return Scaffold(
          appBar: AppBar(title: Text(order.id)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          order.customerName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        StatusChip.forOrder(order.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(order.address),
                    const SizedBox(height: 8),
                    Text(
                      '${order.quantity} gallons · '
                      '₱${order.total} '
                      '(${order.payment == PaymentMethod.cash ? 'cash' : 'GCash'})',
                    ),
                  ],
                ),
              ),
              if (canStartDelivery)
                ElevatedButton(
                  onPressed: _working ? null : () => _startDelivery(store, order),
                  child: const Text('Start delivery'),
                ),
              if (canCompleteDelivery)
                ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProofOfDeliveryScreen(order: order),
                    ),
                  ),
                  child: const Text('Mark as delivered'),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _startDelivery(AppStore store, Order order) async {
    setState(() => _working = true);
    try {
      await store.setStatus(order, OrderStatus.outForDelivery);
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
}
