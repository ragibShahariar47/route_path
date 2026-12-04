import 'dart:math' show cos, pi;

import 'package:latlong2/latlong.dart';

import '../models/models.dart';

class RouteMatch {
  final BusRoute route;
  final double distanceMeters;
  final double progressMeters;

  const RouteMatch({
    required this.route,
    required this.distanceMeters,
    required this.progressMeters,
  });
}

const Distance _distance = Distance();
const double _earthRadiusMeters = 6371000;

double distanceToPolylineMeters(LatLng point, List<LatLng> polyline) {
  if (polyline.length < 2) return double.infinity;

  var nearestDistance = double.infinity;
  for (var index = 0; index < polyline.length - 1; index++) {
    final projection = _projectOntoSegment(
      point,
      polyline[index],
      polyline[index + 1],
    );
    if (projection.distanceMeters < nearestDistance) {
      nearestDistance = projection.distanceMeters;
    }
  }
  return nearestDistance;
}

double progressAlongPolylineMeters(LatLng point, List<LatLng> polyline) {
  if (polyline.length < 2) return 0;

  var distanceBeforeSegment = 0.0;
  var nearestDistance = double.infinity;
  var progress = 0.0;

  for (var index = 0; index < polyline.length - 1; index++) {
    final start = polyline[index];
    final end = polyline[index + 1];
    final projection = _projectOntoSegment(point, start, end);

    if (projection.distanceMeters < nearestDistance) {
      nearestDistance = projection.distanceMeters;
      progress =
          distanceBeforeSegment +
          _distance.as(LengthUnit.Meter, start, projection.point);
    }
    distanceBeforeSegment += _distance.as(LengthUnit.Meter, start, end);
  }
  return progress;
}

/// How far a bus may be from the straight lines between stops and still count
/// as on route. Real roads curve away from those lines.
const double onRouteThresholdMeters = 200;

RouteMatch? nearestRoute(
  LatLng point,
  List<BusRoute> routes, {
  double thresholdMeters = 50,
}) {
  RouteMatch? nearest;
  for (final route in routes) {
    final polyline = route.polyline;
    if (polyline.length < 2) continue;

    final routeDistance = distanceToPolylineMeters(point, polyline);
    if (routeDistance <= thresholdMeters &&
        (nearest == null || routeDistance < nearest.distanceMeters)) {
      nearest = RouteMatch(
        route: route,
        distanceMeters: routeDistance,
        progressMeters: progressAlongPolylineMeters(point, polyline),
      );
    }
  }
  return nearest;
}

bool isWithinRadius(LatLng a, LatLng b, double meters) =>
    _distance.as(LengthUnit.Meter, a, b) <= meters;

_SegmentProjection _projectOntoSegment(LatLng point, LatLng start, LatLng end) {
  final latitudeRadians = point.latitude * (pi / 180);
  final startX =
      (start.longitude - point.longitude) *
      (pi / 180) *
      _earthRadiusMeters *
      cos(latitudeRadians);
  final startY =
      (start.latitude - point.latitude) * (pi / 180) * _earthRadiusMeters;
  final endX =
      (end.longitude - point.longitude) *
      (pi / 180) *
      _earthRadiusMeters *
      cos(latitudeRadians);
  final endY =
      (end.latitude - point.latitude) * (pi / 180) * _earthRadiusMeters;

  final segmentX = endX - startX;
  final segmentY = endY - startY;
  final segmentLengthSquared = segmentX * segmentX + segmentY * segmentY;
  final projectionFraction = segmentLengthSquared == 0
      ? 0.0
      : (-(startX * segmentX + startY * segmentY) / segmentLengthSquared).clamp(
          0.0,
          1.0,
        );
  final projectedPoint = LatLng(
    start.latitude + (end.latitude - start.latitude) * projectionFraction,
    start.longitude + (end.longitude - start.longitude) * projectionFraction,
  );

  return _SegmentProjection(
    point: projectedPoint,
    distanceMeters: _distance.as(LengthUnit.Meter, point, projectedPoint),
  );
}

class _SegmentProjection {
  final LatLng point;
  final double distanceMeters;

  const _SegmentProjection({required this.point, required this.distanceMeters});
}
