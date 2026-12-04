import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import '../utils/geo_utils.dart';

class LiveTrackingService {
  static const _serverTimeout = Duration(seconds: 10);

  final FirebaseDatabase _database;
  final FirebaseFirestore _firestore;

  LiveTrackingService({
    FirebaseDatabase? database,
    FirebaseFirestore? firestore,
  }) : _database =
           database ??
           FirebaseDatabase.instanceFor(
             app: Firebase.app(),
             databaseURL: 'https://route-path-firebase-default-rtdb.asia-southeast1.firebasedatabase.app',
           ),
       _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<LiveBus> watchBus(String busId) async* {
    await for (final event in _database.ref('liveLocations/$busId').onValue) {
      final value = event.snapshot.value;
      if (value is! Map) continue;
      final data = Map<Object?, Object?>.from(value);
      final latitude = (data['latitude'] as num?)?.toDouble();
      final longitude = (data['longitude'] as num?)?.toDouble();
      if (latitude == null || longitude == null) continue;
      yield LiveBus(
        routeId: data['routeId'] as String? ?? '',
        plateNumber: data['plateNumber'] as String? ?? busId,
        driverName: data['driverName'] as String? ?? 'Bus operator',
        rating: (data['rating'] as num?)?.toDouble() ?? 0,
        position: LatLng(latitude, longitude),
        nextStopName: data['nextStopName'] as String? ?? 'Updating',
        stopsRemaining: (data['stopsRemaining'] as num?)?.toInt() ?? 0,
      );
    }
  }

  Future<void> pushOperatorLocation({
    required String driverUid,
    required String driverName,
    String? photoUrl,
    required String companyId,
    required String companyName,
    required LatLng position,
    required List<BusRoute> companyRoutes,
  }) async {
    final match = nearestRoute(
      position,
      companyRoutes,
      thresholdMeters: onRouteThresholdMeters,
    );
    final onRoute = match != null;
    final routeId = match?.route.id ?? '';
    final progress = match?.progressMeters ?? 0;
    var nextStopName = 'Off route';
    var stopsRemaining = 0;
    if (match != null) {
      final stops = match.route.stops;
      final nearestIndex = _nearestStopIndex(stops, position);
      nextStopName = stops[(nearestIndex + 1).clamp(0, stops.length - 1)].name;
      stopsRemaining = stops.length - nearestIndex - 1;
    }

    final reference = _database.ref('liveLocations/$driverUid');
    // Realtime Database writes only complete once the server replies, so
    // without a timeout a missing connection waits forever with no error.
    await reference.onDisconnect().remove().timeout(_serverTimeout);
    await reference.set({
      'latitude': position.latitude,
      'longitude': position.longitude,
      'companyId': companyId,
      'companyName': companyName,
      'routeId': routeId,
      'onRoute': onRoute,
      'progress': progress,
      'driverUid': driverUid,
      'driverName': driverName,
      'photoUrl': photoUrl,
      'nextStopName': nextStopName,
      'stopsRemaining': stopsRemaining,
      'updatedAt': ServerValue.timestamp,
    }).timeout(_serverTimeout);
  }

  Future<void> stopOperatorSharing(String driverUid) async {
    final reference = _database.ref('liveLocations/$driverUid');
    await reference.onDisconnect().cancel().timeout(_serverTimeout);
    await reference.remove().timeout(_serverTimeout);
  }

  Future<List<Stop>> getRouteStops(String routeId) async {
    if (routeId.isEmpty) return const [];
    final snapshot = await _firestore.collection('routes').doc(routeId).get();
    return _routeStops(snapshot.data());
  }

  List<Stop> _routeStops(Map<String, dynamic>? data) {
    final coordinates = data?['stopCoordinates'];
    if (coordinates is! List) return const [];
    return coordinates
        .whereType<Map>()
        .map((item) {
          try {
            return Stop.fromMap(Map<Object?, Object?>.from(item));
          } on FormatException {
            return null;
          }
        })
        .whereType<Stop>()
        .toList(growable: false);
  }

  int _nearestStopIndex(List<Stop> stops, LatLng position) {
    var nearestIndex = 0;
    var nearestDistance = double.infinity;
    for (var index = 0; index < stops.length; index++) {
      final distance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        stops[index].location.latitude,
        stops[index].location.longitude,
      );
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestIndex = index;
      }
    }
    return nearestIndex;
  }

  DateTime? _parseUpdatedAt(Object? value) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Future<void> pushRiderLocation({
    required String riderId,
    required String name,
    String? photoUrl,
    required LatLng position,
  }) async {
    final reference = _database.ref('riderLocations/$riderId');
    await reference.onDisconnect().remove();
    await reference.update({
      'latitude': position.latitude,
      'longitude': position.longitude,
      'name': name,
      'photoUrl': photoUrl,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> shareWith({
    required String ownerUid,
    required String viewerUid,
  }) {
    return _database.ref().update({
      'locationShares/$ownerUid/$viewerUid': true,
      'sharedWithMe/$viewerUid/$ownerUid': true,
    });
  }

  Future<void> unshare({required String ownerUid, required String viewerUid}) {
    return _database.ref().update({
      'locationShares/$ownerUid/$viewerUid': null,
      'sharedWithMe/$viewerUid/$ownerUid': null,
    });
  }

  Future<void> stopRiderSharing(String ownerUid) async {
    final viewersSnapshot = await _database
        .ref('locationShares/$ownerUid')
        .get();
    final updates = <String, Object?>{
      'locationShares/$ownerUid': null,
      'riderLocations/$ownerUid': null,
    };
    final viewers = viewersSnapshot.value;
    if (viewers is Map) {
      for (final entry in Map<Object?, Object?>.from(viewers).entries) {
        if (entry.value == true) {
          updates['sharedWithMe/${entry.key}/$ownerUid'] = null;
        }
      }
    }
    await _database.ref().update(updates);
  }

  Stream<Set<String>> watchMyViewers(String ownerUid) {
    return _database.ref('locationShares/$ownerUid').onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map) return <String>{};
      return Map<Object?, Object?>.from(value).entries
          .where((entry) => entry.value == true)
          .map((entry) => entry.key.toString())
          .toSet();
    });
  }

  Stream<List<SharedRider>> watchSharedRiders(String myUid) {
    final controller = StreamController<List<SharedRider>>();
    final riderDataByUid = <String, Map<Object?, Object?>>{};
    final ownerSubscriptions = <String, StreamSubscription<DatabaseEvent>>{};
    Set<String> ownerUids = {};
    Set<String> myViewerUids = {};
    StreamSubscription<DatabaseEvent>? sharedWithMeSubscription;
    StreamSubscription<DatabaseEvent>? myViewersSubscription;

    void emitRiders() {
      if (controller.isClosed) return;
      final riders = <SharedRider>[];
      for (final ownerUid in ownerUids) {
        final data = riderDataByUid[ownerUid];
        if (data == null) continue;

        final latitude = (data['latitude'] as num?)?.toDouble();
        final longitude = (data['longitude'] as num?)?.toDouble();
        if (latitude == null || longitude == null) continue;

        riders.add(
          SharedRider(
            uid: ownerUid,
            name: data['name'] as String? ?? 'Rider',
            photoUrl: data['photoUrl'] as String?,
            position: LatLng(latitude, longitude),
            updatedAt: _parseUpdatedAt(data['updatedAt']),
            iSharedBack: myViewerUids.contains(ownerUid),
          ),
        );
      }
      riders.sort((first, second) => first.name.compareTo(second.name));
      controller.add(riders);
    }

    void updateOwners(Object? value) {
      final nextOwners = <String>{};
      if (value is Map) {
        nextOwners.addAll(
          Map<Object?, Object?>.from(value).entries
              .where((entry) => entry.value == true)
              .map((entry) => entry.key.toString()),
        );
      }

      for (final uid in ownerSubscriptions.keys.toList()) {
        if (!nextOwners.contains(uid)) {
          ownerSubscriptions.remove(uid)?.cancel();
          riderDataByUid.remove(uid);
        }
      }
      ownerUids = nextOwners;

      for (final ownerUid in ownerUids) {
        if (ownerSubscriptions.containsKey(ownerUid)) continue;
        ownerSubscriptions[ownerUid] = _database
            .ref('riderLocations/$ownerUid')
            .onValue
            .listen((event) {
              final value = event.snapshot.value;
              if (value is Map) {
                riderDataByUid[ownerUid] = Map<Object?, Object?>.from(value);
              } else {
                riderDataByUid.remove(ownerUid);
              }
              emitRiders();
            }, onError: controller.addError);
      }
      emitRiders();
    }

    controller.onListen = () {
      sharedWithMeSubscription = _database
          .ref('sharedWithMe/$myUid')
          .onValue
          .listen(
            (event) => updateOwners(event.snapshot.value),
            onError: controller.addError,
          );
      myViewersSubscription = _database
          .ref('locationShares/$myUid')
          .onValue
          .listen((event) {
            final value = event.snapshot.value;
            myViewerUids = value is Map
                ? Map<Object?, Object?>.from(value).entries
                      .where((entry) => entry.value == true)
                      .map((entry) => entry.key.toString())
                      .toSet()
                : <String>{};
            emitRiders();
          }, onError: controller.addError);
    };
    controller.onCancel = () async {
      await sharedWithMeSubscription?.cancel();
      await myViewersSubscription?.cancel();
      await Future.wait(ownerSubscriptions.values.map((sub) => sub.cancel()));
      ownerSubscriptions.clear();
      riderDataByUid.clear();
    };
    return controller.stream;
  }

  Stream<List<LiveBus>> watchAllBuses() {
    return _database.ref('liveLocations').onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map) return <LiveBus>[];
      final buses = <LiveBus>[];
      for (final entry in Map<Object?, Object?>.from(value).entries) {
        final data = entry.value;
        if (data is! Map) continue;
        try {
          final bus = LiveBus.tryParse(
            entry.key.toString(),
            Map<Object?, Object?>.from(data),
          );
          if (bus != null) buses.add(bus);
        } on FormatException {
          continue;
        } on TypeError {
          continue;
        }
      }
      return buses;
    });
  }

  Stream<List<LiveBus>> watchCompanyBuses(String companyId) {
    // In production, use orderByChild('companyId').equalTo(companyId) with an
    // .indexOn rule for companyId.
    return watchAllBuses().map(
      (buses) => buses.where((bus) => bus.companyId == companyId).toList(),
    );
  }

  static List<LiveBus> filterBusesForRider(
    List<LiveBus> buses,
    LatLng riderPosition, {
    double radiusMeters = 300,
    bool Function(LiveBus)? destinationMatch,
  }) {
    return buses
        .where(
          (bus) =>
              bus.onRoute &&
              isWithinRadius(bus.position, riderPosition, radiusMeters) &&
              (destinationMatch == null || destinationMatch(bus)),
        )
        .toList();
  }

  Stream<Map<String, LiveBus>> watchNearbyBuses() {
    return watchAllBuses().map(
      (buses) => {for (final bus in buses) bus.id: bus},
    );
  }
}
