import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/map/map_config.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../core/utils/phone_dialer.dart';
import '../../data/app_store.dart';
import '../../models/container_ledger.dart';
import '../../models/order.dart';
import '../../models/order_lifecycle.dart';
import '../../services/location_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/map/aqua_map.dart';
import '../../widgets/status_chip.dart';
import 'delivery_navigation_screen.dart';
import 'proof_of_delivery_screen.dart';

class DeliveryDetailsScreen extends StatefulWidget {
  const DeliveryDetailsScreen({super.key, required this.order});

  final Order order;

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  bool _working = false;
  LatLng? _riderPosition;
  int? _customerHeld;

  @override
  void initState() {
    super.initState();
    _loadRiderPosition();
    _loadCustomerHeld();
  }

  Future<void> _loadCustomerHeld() async {
    final customerId = widget.order.customerId;
    if (widget.order.containerOption != ContainerOption.borrow ||
        customerId == null ||
        customerId.isEmpty) {
      return;
    }
    try {
      final state = await AppStore.instance.repository
          .fetchCustomerContainerState(customerId);
      if (mounted) setState(() => _customerHeld = state?.heldContainers ?? 0);
    } catch (_) {
      // The proof screen loads it again and shows the problem there.
    }
  }

  String? _containerLine(Order order) {
    if (order.isPickup) {
      final held = _customerHeld;
      return 'Empty pickup: collect up to ${order.pickupQuantity}'
          '${held == null ? '' : ' (customer holds $held)'}';
    }
    if (order.containerOption == null) return null;
    final parts = <String>[];
    final refill = order.refillQuantity;
    if (refill > 0) {
      if (order.containerOption == ContainerOption.borrow) {
        final held = _customerHeld;
        if (held == null) {
          parts.add('Station containers');
        } else {
          final empties = expectedEmpties(
            heldContainers: held,
            containersDelivered: refill,
          );
          parts.add(
            empties == 0
                ? 'Station containers · no empties to collect'
                : 'Collect $empties empt${empties == 1 ? 'y' : 'ies'}',
          );
        }
      } else {
        parts.add('Refills in customer\'s own containers');
      }
    }
    final sold = order.sellQuantity;
    if (sold > 0) {
      parts.add('Sells $sold new container${sold == 1 ? '' : 's'}');
    }
    return parts.join(' · ');
  }

  Future<void> _loadRiderPosition() async {
    final permission = await LocationService.instance.ensurePermission();
    if (!mounted || permission != LocationPermissionResult.granted) return;
    try {
      final position = await LocationService.instance.currentPosition();
      if (mounted && position != null) {
        setState(() => _riderPosition = position);
      }
    } catch (_) {}
  }

  void _navigate(Order order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeliveryNavigationScreen(order: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final order = widget.order;

    return Scaffold(
      appBar: AppBar(title: const Text('Delivery details')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final user = store.currentUserProfile;
          final allowed = user == null
              ? const <OrderStatus>[]
              : OrderLifecycle.allowedNext(order: order, user: user);
          final canStartDelivery = allowed.contains(OrderStatus.outForDelivery);
          final canCompleteDelivery = allowed.contains(OrderStatus.delivered);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              AppCard(
                child: Row(
                  children: [
                    InitialsAvatar(order.customerName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(order.customerName, style: context.tTitle),
                          Text(order.phone, style: context.tBody),
                        ],
                      ),
                    ),
                    StatusChip.forOrder(order.status),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Call customer',
                      onPressed: () => openDialer(context, order.phone),
                      icon: const Icon(LucideIcons.phone),
                    ),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.hasDeliveryPin
                          ? 'Delivery pin'
                          : 'No pin, using the address',
                      style: context.tTitle,
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AquaMap(
                        height: 220,
                        center: order.hasDeliveryPin
                            ? LatLng(order.deliveryLat!, order.deliveryLng!)
                            : MapConfig.defaultCenter,
                        zoom: 15,
                        fitPoints: [
                          if (order.hasDeliveryPin)
                            LatLng(order.deliveryLat!, order.deliveryLng!),
                          ?_riderPosition,
                        ],
                        interactive: false,
                        markers: [
                          if (order.hasDeliveryPin)
                            AquaMapMarker(
                              point: LatLng(
                                order.deliveryLat!,
                                order.deliveryLng!,
                              ),
                              icon: LucideIcons.mapPin,
                              color: AppColors.primary,
                            ),
                          if (_riderPosition != null)
                            AquaMapMarker(
                              point: _riderPosition!,
                              icon: LucideIcons.motorbike,
                              color: AppColors.success,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    CustomButton(
                      label: 'Navigate',
                      icon: LucideIcons.navigation,
                      onPressed: () => _navigate(order),
                    ),
                  ],
                ),
              ),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        LucideIcons.mapPin,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Delivery address', style: context.tTitle),
                          Text(order.address, style: context.tBody),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Order ${order.id}', style: context.tTitle),
                    const SizedBox(height: 6),
                    for (final item in order.items)
                      InfoRow(item.label, peso(item.subtotal)),
                    if (order.isPickup) InfoRow(order.itemLabel, ''),
                    if (_containerLine(order) case final line?)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.package,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                line,
                                style: context.tTitle.copyWith(
                                  fontSize: 13,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    InfoRow(
                      order.isPickup ? 'Pickup fee' : 'Delivery fee',
                      order.deliveryFee == 0 ? 'Free' : peso(order.deliveryFee),
                    ),
                    const Divider(height: 20),
                    InfoRow(
                      order.payment == PaymentMethod.gcash
                          ? (order.isGcashPaid
                                ? 'Paid by GCash'
                                : 'GCash, station still checking')
                          : 'Collect cash',
                      peso(order.total),
                      bold: true,
                    ),
                  ],
                ),
              ),
              if (order.notes.isNotEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Instructions', style: context.tTitle),
                      Text(order.notes, style: context.tBody),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (canStartDelivery)
                CustomButton(
                  label: 'Mark as out for delivery',
                  isOutlined: true,
                  icon: LucideIcons.motorbike,
                  isLoading: _working,
                  onPressed: () => _startDelivery(store, order),
                ),
              if (canCompleteDelivery) ...[
                const SizedBox(height: 12),
                CustomButton(
                  label: 'Mark as delivered',
                  icon: LucideIcons.circleCheck,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProofOfDeliveryScreen(order: order),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You will add a photo as proof on the next screen.',
                  textAlign: TextAlign.center,
                  style: context.tBody.copyWith(fontSize: 12),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _startDelivery(AppStore store, Order order) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await store.setStatus(order, OrderStatus.outForDelivery);
      if (mounted) {
        showToast(context, 'Customer notified: your order is on the way.');
      }
    } on LifecycleException catch (error) {
      if (mounted) showToast(context, error.message);
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
}
