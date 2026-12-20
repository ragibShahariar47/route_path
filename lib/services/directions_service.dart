import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import 'fare_calculator.dart';
import 'stop_catalog.dart';

/// One way to reach the destination: board here, get off there.
class TripOption {
  final List<CatalogRoute> routes;
  final int boardIndex;
  final int destinationIndex;
  final double walkMeters;

  TripOption({
    required this.routes,
    required this.boardIndex,
    required this.destinationIndex,
    required this.walkMeters,
  });

  CatalogRoute get route => routes.first;

  Set<String> get routeIds => routes.map((r) => r.id).toSet();

  /// Bus names that follow exactly this route.
  String get busNames => routes.map((r) => r.busName).join(', ');

  String get companyNames => routes
      .map((r) => r.companyName)
      .where((name) => name.isNotEmpty)
      .toSet()
      .join(', ');

  /// Stops from where you board to where you get off, in travel order.
  List<Stop> get journey {
    final stops = route.stops;
    if (boardIndex <= destinationIndex) {
      return stops.sublist(boardIndex, destinationIndex + 1);
    }
    return stops.sublist(destinationIndex, boardIndex + 1).reversed.toList();
  }

  Stop get boardStop => route.stops[boardIndex];
  Stop get destinationStop => route.stops[destinationIndex];

  /// Distance along the route stops (straight lines between stops).
  double get distanceMeters {
    const distance = Distance();
    final points = journey;
    var total = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      total += distance.as(
        LengthUnit.Meter,
        points[i].location,
        points[i + 1].location,
      );
    }
    return total;
  }

  int get fareTaka => estimateFareTaka(distanceMeters, minibus: route.minibus);

  int get walkMinutes => (walkMeters / 80).ceil();
}

/// A bus only counts as "near you" if one of its stops is this close.
const double maxWalkToStopMeters = 500;

/// Finds which buses take a rider to a destination and what the trip costs.
class DirectionsService {
  final StopCatalog _catalog;

  DirectionsService({StopCatalog? catalog})
    : _catalog = catalog ?? StopCatalog.shared;

  static String _key(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  static int _indexOf(CatalogRoute route, String name) {
    final wanted = _key(name);
    return route.stops.indexWhere((stop) => _key(stop.name) == wanted);
  }

  /// Names of the stops from which [destinationName] can be reached.
  Future<List<String>> boardingStops(String destinationName) async {
    final names = <String, String>{};
    for (final route in await _catalog.routes()) {
      if (_indexOf(route, destinationName) < 0) continue;
      for (final stop in route.stops) {
        if (_key(stop.name) != _key(destinationName)) {
          names.putIfAbsent(_key(stop.name), () => stop.name);
        }
      }
    }
    final sorted = names.values.toList()..sort();
    return sorted;
  }

  /// Every bus route that stops at [destinationName].
  Future<List<CatalogRoute>> routesServing(String destinationName) async {
    return [
      for (final route in await _catalog.routes())
        if (_indexOf(route, destinationName) >= 0) route,
    ];
  }

  /// Options to reach [destinationName], best first.
  ///
  /// Give either [origin] (the rider's position, so the nearest stop on each
  /// route is used, if within [maxWalkMeters]) or [originStopName]. Buses that follow exactly the same
  /// stops are merged into one option.
  Future<List<TripOption>> plan({
    required String destinationName,
    LatLng? origin,
    String? originStopName,
    double maxWalkMeters = maxWalkToStopMeters,
  }) async {
    const distance = Distance();
    final options = <String, TripOption>{};
    final merged = <String, List<CatalogRoute>>{};
    for (final route in await _catalog.routes()) {
      final destination = _indexOf(route, destinationName);
      if (destination < 0) continue;

      int board;
      double walk = 0;
      if (originStopName != null) {
        board = _indexOf(route, originStopName);
      } else if (origin != null) {
        board = -1;
        var nearest = double.infinity;
        for (var i = 0; i < route.stops.length; i++) {
          if (i == destination) continue;
          final meters = distance.as(
            LengthUnit.Meter,
            origin,
            route.stops[i].location,
          );
          if (meters < nearest) {
            nearest = meters;
            board = i;
          }
        }
        walk = nearest;
        // This route never comes close enough to the rider.
        if (walk > maxWalkMeters) continue;
      } else {
        return const [];
      }
      if (board < 0 || board == destination) continue;

      final key =
          '${route.stops.map((s) => _key(s.name)).join('>')}|$board|$destination|${route.minibus}';
      merged.putIfAbsent(key, () => []).add(route);
      options[key] = TripOption(
        routes: merged[key]!,
        boardIndex: board,
        destinationIndex: destination,
        walkMeters: walk,
      );
    }
    final list = options.values.toList()
      ..sort((a, b) {
        final byWalk = a.walkMeters.compareTo(b.walkMeters);
        return byWalk != 0 ? byWalk : a.fareTaka.compareTo(b.fareTaka);
      });
    return list;
  }
}
