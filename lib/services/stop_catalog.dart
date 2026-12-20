import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import 'places_service.dart';

/// One bus's route, with every stop resolved to coordinates.
class CatalogRoute {
  /// Same id the map screen gives this bus's route: the bus's `routeId`, or
  /// `bus-<busId>` when it has none.
  final String id;
  final String busId;
  final String busName;
  final String companyId;
  final String companyName;
  final String name;
  final bool minibus;
  final List<Stop> stops;

  const CatalogRoute({
    required this.id,
    required this.busId,
    required this.busName,
    required this.companyId,
    required this.companyName,
    required this.name,
    required this.minibus,
    required this.stops,
  });

  BusRoute toBusRoute() =>
      BusRoute(id: id, companyId: companyId, name: name, stops: stops);
}

/// A stop name a rider can search for.
class CatalogStopName {
  final String name;
  final int busCount;
  const CatalogStopName(this.name, this.busCount);
}

/// Every bus route and stop, read once from Firestore (`buses` + `stops`).
class StopCatalog {
  static final StopCatalog shared = StopCatalog();

  final FirebaseFirestore _firestore;
  Future<void>? _loading;
  List<CatalogRoute> _routes = const [];
  List<CatalogStopName> _stopNames = const [];

  StopCatalog({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<CatalogRoute>> routes() async {
    await _ensureLoaded();
    return _routes;
  }

  /// Stop names on at least one route, busiest first.
  Future<List<CatalogStopName>> stopNames() async {
    await _ensureLoaded();
    return _stopNames;
  }

  /// Forget the cached data so the next call reads Firestore again.
  void refresh() => _loading = null;

  Future<void> _ensureLoaded() {
    return _loading ??= _load().onError<Object>((error, stackTrace) {
      _loading = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<void> _load() async {
    final stopSnapshot = await _firestore.collection('stops').get();
    final busSnapshot = await _firestore.collection('buses').get();

    final saved = <String, Stop>{};
    for (final doc in stopSnapshot.docs) {
      try {
        saved[doc.id] = Stop.fromMap(doc.data(), fallbackName: doc.id);
      } on FormatException {
        continue;
      }
    }

    final routes = <CatalogRoute>[];
    final counts = <String, int>{};
    final displayNames = <String, String>{};

    for (final doc in busSnapshot.docs) {
      final data = doc.data();
      final route = (data['route'] as String?) ?? '';
      final routeNames = route
          .split('⇄')
          .map((name) => name.trim())
          .where((name) => name.isNotEmpty)
          .toList();
      final listed = data['stops'] ?? data['stopKeys'];
      final names = routeNames.length >= 2
          ? routeNames
          : (listed is List ? listed : const <dynamic>[])
                .whereType<String>()
                .map((name) => name.trim())
                .where((name) => name.isNotEmpty)
                .toList();
      if (names.length < 2) continue;

      final stops = <Stop>[];
      for (final name in names) {
        final stop = saved[PlacesService.slugify(name)] ?? _builtIn(name);
        if (stop != null) stops.add(stop);
      }
      if (stops.length < 2) continue;

      for (final stop in stops) {
        final key = PlacesService.slugify(stop.name);
        counts[key] = (counts[key] ?? 0) + 1;
        displayNames.putIfAbsent(key, () => stop.name);
      }

      final busName = (data['name'] as String?) ?? doc.id;
      final service = '${data['serviceType'] ?? ''} $busName'.toLowerCase();
      final routeId = (data['routeId'] as String?) ?? '';
      routes.add(
        CatalogRoute(
          id: routeId.isNotEmpty ? routeId : 'bus-${doc.id}',
          busId: doc.id,
          busName: busName,
          companyId:
              (data['companyId'] as String?) ?? (data['id'] as String?) ?? '',
          companyName:
              (data['companyName'] as String?) ??
              (data['name'] as String?) ??
              '',
          name: route.isEmpty ? busName : route,
          minibus: service.contains('mini'),
          stops: stops,
        ),
      );
    }

    final stopNames =
        counts.entries
            .map((e) => CatalogStopName(displayNames[e.key]!, e.value))
            .toList()
          ..sort((a, b) {
            final byCount = b.busCount.compareTo(a.busCount);
            return byCount != 0 ? byCount : a.name.compareTo(b.name);
          });

    _routes = routes;
    _stopNames = stopNames;
  }

  Stop? _builtIn(String name) {
    final LatLng? location = PlacesService.builtInLocation(name);
    if (location == null) return null;
    return Stop(
      id: name,
      name: name.replaceAll('_', ' '),
      location: location,
      routeCount: 1,
      walkMinutes: 0,
    );
  }
}
