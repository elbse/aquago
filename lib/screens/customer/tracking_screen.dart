import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/phone_dialer.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/info_row.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/order_actions.dart';
import '../../widgets/order_timeline.dart';
import '../../widgets/proof_photo.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/store_stream_state.dart';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:latlong2/latlong.dart';

import '../../core/map/map_config.dart';
import '../../models/container_ledger.dart';
import '../../models/geo_utils.dart';
import '../../services/order_repository.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/map/aqua_map.dart';
import 'gcash_payment_screen.dart';

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key, this.store});

  final AppStore? store;

  @override
  Widget build(BuildContext context) {
    final appStore = store ?? AppStore.instance;

    return ListenableBuilder(
      listenable: appStore,
      builder: (context, _) {
        final order = appStore.currentOrder;
        return StoreStreamState(
          ready: appStore.ordersReady,
          error: appStore.ordersError,
          onRetry: appStore.retryOrders,
          errorLabel: 'Could not load your orders.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const PageTitle('Track order'),
              if (order == null)
                AppCard(
                  child: Text(
                    'You have no orders yet. Place one from Home.',
                    style: context.tBody,
                  ),
                )
              else ...[
                AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.id,
                              style: context.tTitle.copyWith(fontSize: 16),
                            ),
                            Text(
                              '${order.itemLabel} · ${peso(order.total)} · ${order.payment.shortLabel}',
                              style: context.tBody,
                            ),
                          ],
                        ),
                      ),
                      StatusChip.forOrder(order.status),
                    ],
                  ),
                ),
                if (order.payment == PaymentMethod.gcash &&
                    order.status != OrderStatus.cancelled &&
                    !order.isGcashPaid)
                  _GcashPaymentCard(order: order),
                AppCard(child: OrderTimeline(order: order)),
                if (order.status == OrderStatus.outForDelivery) ...[
                  const SectionHeader('Rider location'),
                  _LiveLocationCard(
                    order: order,
                    repository: appStore.repository,
                  ),
                ],
                if (order.rider != null && order.isActive) ...[
                  const SectionHeader('Your rider'),
                  AppCard(
                    child: Row(
                      children: [
                        InitialsAvatar(order.rider!),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(order.rider!, style: context.tTitle),
                              Text(
                                order.status == OrderStatus.outForDelivery
                                    ? 'Arriving in about 15 minutes'
                                    : 'Assigned to your order',
                                style: context.tBody.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filled(
                          tooltip: 'Call rider',
                          onPressed: () => dialUser(context, order.riderId),
                          icon: const Icon(LucideIcons.phone),
                        ),
                      ],
                    ),
                  ),
                ],
                const SectionHeader('Delivery address'),
                AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.mapPin,
                          size: 20,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.address,
                              style: context.tTitle.copyWith(fontSize: 14),
                            ),
                            // Container hint for active borrow orders
                            if (order.isActive &&
                                (order.containerOption ==
                                        ContainerOption.borrow ||
                                    appStore.myHeldContainers > 0)) ...[
                              const SizedBox(height: 4),
                              _ContainerHint(
                                order: order,
                                held: appStore.myHeldContainers,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (order.proof != null) ...[
                  const SectionHeader('Delivery photo'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: ProofPhoto(
                            proof: order.proof,
                            orderId: order.id,
                            stamp:
                                '${dayTimeLabel(order.proof!.deliveredAt)} · ${order.address}',
                          ),
                        ),
                        const SizedBox(height: 12),
                        InfoRow('Received by', order.proof!.receivedBy),
                        if (order.rider != null)
                          InfoRow('Delivered by', order.rider!),
                      ],
                    ),
                  ),
                ],
                CustomerCancelOrderButton(order: order),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Reminds the customer to pay a GCash order, or that the station is
/// still checking the reference they sent.
class _GcashPaymentCard extends StatelessWidget {
  const _GcashPaymentCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final waiting = order.paymentStatus == PaymentStatus.submitted;
    return AppCard(
      color: waiting ? AppColors.surface : AppColors.primaryLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                waiting ? LucideIcons.clock : LucideIcons.qrCode,
                color: waiting ? AppColors.warning : AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(order.paymentStatus.label, style: context.tTitle),
              ),
            ],
          ),
          if (waiting && order.gcashReference != null) ...[
            const SizedBox(height: 6),
            Text(
              'Reference ${order.gcashReference}',
              style: context.tBody,
            ),
          ],
          const SizedBox(height: 12),
          CustomButton(
            label: waiting ? 'Update reference number' : 'Pay with GCash',
            isOutlined: waiting,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => GcashPaymentScreen(order: order),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveLocationCard extends StatefulWidget {
  const _LiveLocationCard({required this.order, required this.repository});

  final Order order;
  final OrderRepository repository;

  @override
  State<_LiveLocationCard> createState() => _LiveLocationCardState();
}

class _LiveLocationCardState extends State<_LiveLocationCard> {
  late Timer _freshnessTimer;

  @override
  void initState() {
    super.initState();
    _freshnessTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _freshnessTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return AppCard(
      child: StreamBuilder<Map<String, dynamic>?>(
        stream: widget.repository.watchLiveLocation(order.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rider location', style: context.tTitle),
                const SizedBox(height: 8),
                Text(
                  'Could not load the rider location.',
                  style: context.tBody.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            );
          }
          final data = snapshot.data;
          final location = data?['location'];
          final updatedAt = data?['updatedAt'];
          DateTime? updated;
          if (updatedAt is DateTime) updated = updatedAt;
          final GeoPoint? geo = location is GeoPoint ? location : null;
          final fresh = isLiveLocationFresh(
            updatedAt: updated,
            now: DateTime.now(),
            staleThreshold: MapConfig.liveLocationStaleThreshold,
          );
          final riderPoint = fresh && geo != null
              ? LatLng(geo.latitude, geo.longitude)
              : null;
          final station = StationSettingsService.instance.settings;
          final stationPoint =
              station.latitude != null && station.longitude != null
              ? LatLng(station.latitude!, station.longitude!)
              : null;
          final points = <LatLng>[
            if (order.hasDeliveryPin)
              LatLng(order.deliveryLat!, order.deliveryLng!),
            ?riderPoint,
            ?stationPoint,
          ];
          String statusText;
          if (riderPoint == null) {
            statusText = updated == null
                ? 'Waiting for the rider\'s location'
                : 'Rider location unavailable';
          } else {
            final seconds = DateTime.now().difference(updated!).inSeconds;
            statusText = 'Updated ${seconds < 1 ? 0 : seconds} s ago';
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Rider location', style: context.tTitle),
                  ),
                  if (riderPoint != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'LIVE',
                        style: context.tBody.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AquaMap(
                  height: 260,
                  fitPoints: points.isEmpty ? null : points,
                  polylines: [
                    if (riderPoint != null && order.hasDeliveryPin)
                      AquaMapPolyline(
                        points: [
                          riderPoint,
                          LatLng(order.deliveryLat!, order.deliveryLng!),
                        ],
                        color: AppColors.primary,
                        width: 5,
                      ),
                  ],
                  markers: [
                    if (order.hasDeliveryPin)
                      AquaMapMarker(
                        point: LatLng(order.deliveryLat!, order.deliveryLng!),
                        icon: LucideIcons.mapPin,
                        color: AppColors.primary,
                      ),
                    if (riderPoint != null)
                      AquaMapMarker(
                        point: riderPoint,
                        icon: LucideIcons.motorbike,
                        color: AppColors.success,
                      ),
                    if (stationPoint != null)
                      AquaMapMarker(
                        point: stationPoint,
                        icon: LucideIcons.building2,
                        color: AppColors.textSecondary,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(statusText, style: context.tBody),
            ],
          );
        },
      ),
    );
  }
}

class _ContainerHint extends StatelessWidget {
  const _ContainerHint({required this.order, required this.held});
  final Order order;

  /// Station containers the customer holds now.
  final int held;

  @override
  Widget build(BuildContext context) {
    final delivered = order.refillQuantity;
    final empties = order.isPickup
        ? order.pickupQuantity
        : order.containerOption == ContainerOption.borrow
        ? expectedEmpties(heldContainers: held, containersDelivered: delivered)
        : 0;
    return Text(
      empties > 0
          ? 'You hold $held · rider will collect $empties empty container${empties == 1 ? '' : 's'}'
          : 'You hold $held station container${held == 1 ? '' : 's'}',
      style: context.tBody.copyWith(
        fontSize: 12,
        color: AppColors.primaryDark,
      ),
    );
  }
}
