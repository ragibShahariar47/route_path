import '../models/models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import 'stop_catalog.dart';

/// Finds bus stops by name and resolves them to coordinates.
class PlacesService {
  final FirebaseFirestore _firestore;

  PlacesService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const _stopLocations = <String, LatLng>{
    'postagola': LatLng(23.6948, 90.4357),
    'dholairpar': LatLng(23.7046, 90.4379),
    'jatrabari': LatLng(23.7105, 90.4330),
    'sayedabad': LatLng(23.7246, 90.4257),
    'mugdapara': LatLng(23.7387, 90.4291),
    'bashabo': LatLng(23.7485, 90.4342),
    'khilgaon': LatLng(23.7505, 90.4261),
    'malibagh railgate': LatLng(23.7554, 90.4148),
    'rampura bridge': LatLng(23.7625, 90.4219),
    'merul': LatLng(23.7770, 90.4267),
    'badda': LatLng(23.7806, 90.4252),
    'notun bazar': LatLng(23.7936, 90.4256),
    'nadda': LatLng(23.8050, 90.4274),
    'jamuna future park': LatLng(23.8151, 90.4274),
    'kuril bishwa road': LatLng(23.8235, 90.4259),
    'kuril chourasta': LatLng(23.8248, 90.4267),
    'khilkhet': LatLng(23.8306, 90.4241),
    'airport': LatLng(23.8514, 90.4057),
    'jashimuddin': LatLng(23.8617, 90.4005),
    'rajlakshmi': LatLng(23.8684, 90.4012),
    'azampur': LatLng(23.8759, 90.4007),
    'house building': LatLng(23.8859, 90.4008),
    'diabari': LatLng(23.8936, 90.3773),
  };

  Future<List<Stop>> getRouteStops(List<String> names) async {
    final stops = <Stop>[];
    for (final name in names) {
      final snapshot = await _firestore
          .collection('stops')
          .doc(_slugify(name))
          .get();
      final data = snapshot.data();
      if (data != null) {
        stops.add(Stop.fromMap(data, fallbackName: name));
        continue;
      }
      final location = _stopLocations[name.toLowerCase()];
      if (location != null) {
        stops.add(
          Stop(
            id: name,
            name: name,
            location: location,
            routeCount: 1,
            walkMinutes: 0,
          ),
        );
      }
    }
    return stops;
  }

  String _slugify(String value) => slugify(value);

  /// Same document id the stop tool writes: lowercase, symbols become `-`.
  static String slugify(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  /// Built-in fallback coordinates for a few stops, used only when the stop
  /// has no document in Firestore.
  static LatLng? builtInLocation(String name) =>
      _stopLocations[name.replaceAll('_', ' ').trim().toLowerCase()];

  /// Suggests real stop names from the buses and stops in Firestore.
  ///
  /// An empty query returns the busiest stops. Names that start with the
  /// query come first, then names that contain it.
  Future<List<String>> autocomplete(String query) async {
    final names = await StopCatalog.shared.stopNames();
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return names.take(8).map((s) => s.name).toList();
    final starts = <String>[];
    final contains = <String>[];
    for (final stop in names) {
      final lower = stop.name.toLowerCase();
      if (lower.startsWith(text)) {
        starts.add(stop.name);
      } else if (lower.contains(text)) {
        contains.add(stop.name);
      }
    }
    return [...starts, ...contains].take(8).toList();
  }

  /// TODO(api): fetch nearby stops with a bounding-box Firestore query, or
  /// for RoutePath's scale, fetch all stops once and filter client-side by
  /// distance from the user's current LatLng (geolocator's
  /// Geolocator.distanceBetween is enough — no geohash needed yet).
  Future<List<Stop>> getNearbyStops(LatLng userLocation) async {
    final snapshot = await _firestore.collection('stops').get();
    final stops = snapshot.docs
        .map((doc) => Stop.fromMap(doc.data(), fallbackName: doc.id))
        .toList();
    final distance = const Distance();
    stops.sort(
      (first, second) => distance
          .as(LengthUnit.Meter, userLocation, first.location)
          .compareTo(
            distance.as(LengthUnit.Meter, userLocation, second.location),
          ),
    );
    return stops.take(8).toList();
  }
}
