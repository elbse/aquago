import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/map/map_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/geo_utils.dart';
import '../../models/order.dart';
import '../../services/location_service.dart';
import '../../services/routing_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/map/aqua_map.dart';

class DeliveryNavigationScreen extends StatefulWidget {
  const DeliveryNavigationScreen({super.key, required this.order});

  final Order order;

  @override
  State<DeliveryNavigationScreen> createState() =>
      _DeliveryNavigationScreenState();
}

class _DeliveryNavigationScreenState extends State<DeliveryNavigationScreen> {
  StreamSubscription<Position>? _positionSubscription;
  LatLng? _riderPosition;
  bool _loadingLocation = true;
  String? _locationError;
  RoadRoute? _roadRoute;
  bool _loadingRoute = false;
  String? _routeError;
  LatLng? _lastRouteRiderPosition;
  Timer? _routeDebounce;
  int _routeRequestId = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_startLocationUpdates());
  }

  @override
  void dispose() {
    unawaited(_positionSubscription?.cancel());
    _routeDebounce?.cancel();
    super.dispose();
  }

  void _scheduleRoadRoute(LatLng destination) {
    final rider = _riderPosition;
    if (rider == null) return;
    final previous = _lastRouteRiderPosition;
    if (previous != null && haversineMeters(previous, rider) < 25) {
      return;
    }

    _routeDebounce?.cancel();
    _routeDebounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_loadRoadRoute(destination));
    });
  }

  Future<void> _loadRoadRoute(LatLng destination) async {
    final rider = _riderPosition;
    if (rider == null) return;

    final requestId = ++_routeRequestId;
    setState(() {
      _loadingRoute = true;
      _routeError = null;
    });
    try {
      final route = await RoutingService.instance.route(
        from: rider,
        to: destination,
      );
      if (!mounted || requestId != _routeRequestId) return;
      setState(() {
        _roadRoute = route;
        _lastRouteRiderPosition = rider;
        _loadingRoute = false;
      });
    } catch (error) {
      if (!mounted || requestId != _routeRequestId) return;
      setState(() {
        _roadRoute = null;
        _loadingRoute = false;
        _routeError = 'Could not load the road route.';
        _lastRouteRiderPosition = rider;
      });
    }
  }

  Future<void> _startLocationUpdates() async {
    setState(() {
      _loadingLocation = true;
      _locationError = null;
    });
    final permission = await LocationService.instance.ensurePermission();
    if (!mounted) return;
    if (permission != LocationPermissionResult.granted) {
      setState(() {
        _loadingLocation = false;
        _locationError = LocationService.instance.failureMessage(permission);
      });
      return;
    }

    try {
      final current = await LocationService.instance.currentPosition();
      if (!mounted) return;
      setState(() => _riderPosition = current);
      final orderDestination = widget.order.hasDeliveryPin
          ? LatLng(widget.order.deliveryLat!, widget.order.deliveryLng!)
          : null;
      if (orderDestination != null) {
        unawaited(_loadRoadRoute(orderDestination));
      }
      _positionSubscription = LocationService.instance
          .positionStream(distanceFilter: 5)
          .listen(
            (position) {
              if (mounted) {
                final rider = LatLng(position.latitude, position.longitude);
                setState(() => _riderPosition = rider);
                final destination = widget.order.hasDeliveryPin
                    ? LatLng(
                        widget.order.deliveryLat!,
                        widget.order.deliveryLng!,
                      )
                    : null;
                if (destination != null) {
                  _scheduleRoadRoute(destination);
                }
              }
            },
            onError: (Object error) {
              if (mounted) {
                setState(
                  () => _locationError = 'Could not update your location.',
                );
              }
            },
          );
    } catch (error) {
      if (mounted) {
        setState(() => _locationError = 'Could not get your location: $error');
      }
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final destination = order.hasDeliveryPin
        ? LatLng(order.deliveryLat!, order.deliveryLng!)
        : null;
    final points = <LatLng>[?destination, ?_riderPosition];
    final center = _riderPosition ?? destination ?? MapConfig.defaultCenter;
    final straightDistance = destination != null && _riderPosition != null
        ? Distance().as(LengthUnit.Meter, _riderPosition!, destination)
        : null;
    final distance = _roadRoute?.distanceMeters ?? straightDistance;
    final durationMinutes = _roadRoute == null
        ? null
        : (_roadRoute!.durationSeconds / 60).ceil();

    return Scaffold(
      appBar: AppBar(title: const Text('Navigate delivery')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          AquaMap(
            center: center,
            zoom: 15,
            fitPoints: points.isEmpty ? null : points,
            polylines: [
              if (_roadRoute != null)
                AquaMapPolyline(
                  points: _roadRoute!.points,
                  color: AppColors.primary,
                  width: 6,
                )
              else if (destination != null && _riderPosition != null)
                AquaMapPolyline(
                  points: [_riderPosition!, destination],
                  color: AppColors.primary.withValues(alpha: 0.55),
                  width: 5,
                ),
            ],
            markers: [
              if (destination != null)
                AquaMapMarker(
                  point: destination,
                  icon: LucideIcons.mapPin,
                  color: AppColors.primary,
                  size: 48,
                ),
              if (_riderPosition != null)
                AquaMapMarker(
                  point: _riderPosition!,
                  icon: LucideIcons.motorbike,
                  color: AppColors.success,
                ),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: AppCard(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.userRound,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            order.customerName,
                            style: context.tTitle.copyWith(fontSize: 15),
                          ),
                        ),
                        if (order.phone.isNotEmpty)
                          Text(order.phone, style: context.tBody),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          LucideIcons.mapPin,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(order.address, style: context.tBody),
                        ),
                      ],
                    ),
                    if (distance != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _roadRoute == null
                            ? '${formatDistance(distance)} straight-line distance'
                            : '${formatDistance(distance)} road distance'
                                  '${durationMinutes == null ? '' : ' · about $durationMinutes min'}',
                        style: context.tBody,
                      ),
                    ],
                    if (_loadingRoute) ...[
                      const SizedBox(height: 6),
                      const LinearProgressIndicator(),
                    ] else if (_routeError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _routeError!,
                        style: context.tBody.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (destination == null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'No delivery pin. Ask the customer or station to add one.',
                        style: context.tBody.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (_loadingLocation) ...[
                      const SizedBox(height: 6),
                      const LinearProgressIndicator(),
                    ] else if (_locationError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _locationError!,
                        style: context.tBody.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _startLocationUpdates,
                          child: const Text('Retry location'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
