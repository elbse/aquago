import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../core/map/map_config.dart';

class RoadRoute {
  const RoadRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
}

class RoutingService {
  RoutingService._();
  static final instance = RoutingService._();

  Future<RoadRoute> route({required LatLng from, required LatLng to}) async {
    final origin = '${from.longitude},${from.latitude}';
    final destination = '${to.longitude},${to.latitude}';
    final uri = Uri.parse(
      '${MapConfig.routingBaseUrl}/$origin;$destination'
      '?overview=full&geometries=geojson&steps=true',
    );
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw RoutingException(
        'Routing request failed (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['code'] != 'Ok' ||
        decoded['routes'] is! List ||
        (decoded['routes'] as List).isEmpty) {
      throw RoutingException('No road route could be found.');
    }

    final route = (decoded['routes'] as List).first;
    if (route is! Map<String, dynamic>) {
      throw RoutingException('The route response was invalid.');
    }
    final geometry = route['geometry'];
    if (geometry is! Map<String, dynamic> ||
        geometry['type'] != 'LineString' ||
        geometry['coordinates'] is! List) {
      throw RoutingException('The route geometry was invalid.');
    }

    final points = <LatLng>[];
    for (final coordinate in geometry['coordinates'] as List) {
      if (coordinate is! List || coordinate.length < 2) continue;
      final longitude = (coordinate[0] as num).toDouble();
      final latitude = (coordinate[1] as num).toDouble();
      points.add(LatLng(latitude, longitude));
    }
    if (points.length < 2) {
      throw RoutingException('The route geometry was empty.');
    }

    final distance = (route['distance'] as num?)?.toDouble();
    final duration = (route['duration'] as num?)?.toDouble();
    if (distance == null || duration == null) {
      throw RoutingException('The route details were invalid.');
    }
    return RoadRoute(
      points: points,
      distanceMeters: distance,
      durationSeconds: duration,
    );
  }
}

class RoutingException implements Exception {
  const RoutingException(this.message);

  final String message;

  @override
  String toString() => message;
}
