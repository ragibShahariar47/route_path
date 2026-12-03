import 'package:latlong2/latlong.dart';

import '../data/road_paths.dart';

/// A bus stop. In production this is a Firestore document under the
/// `stops` collection.
class Stop {
  final String id;
  final String name;
  final LatLng location;
  final int routeCount;
  final double walkMinutes;

  const Stop({
    required this.id,
    required this.name,
    required this.location,
    required this.routeCount,
    required this.walkMinutes,
  });

  factory Stop.fromMap(Map<Object?, Object?> data, {String? fallbackName}) {
    final latitude =
        (data['latitude'] as num?)?.toDouble() ??
        (data['lat'] as num?)?.toDouble();
    final longitude =
        (data['longitude'] as num?)?.toDouble() ??
        (data['lng'] as num?)?.toDouble();
    if (latitude == null || longitude == null) {
      throw const FormatException(
        'A stop must include latitude and longitude.',
      );
    }
    final name = data['name'] as String? ?? fallbackName ?? 'Unnamed stop';
    return Stop(
      id: data['id'] as String? ?? name,
      name: name,
      location: LatLng(latitude, longitude),
      routeCount: (data['routeCount'] as num?)?.toInt() ?? 1,
      walkMinutes: (data['walkMinutes'] as num?)?.toDouble() ?? 0,
    );
  }

  // TODO(api): factory Stop.fromFirestore(DocumentSnapshot doc) => Stop(
  //   id: doc.id,
  //   name: doc['name'],
  //   location: LatLng(doc['lat'], doc['lng']),
  //   routeCount: doc['routeCount'],
  //   walkMinutes: doc['walkMinutes'],
  // );
}

class TransportCompany {
  final String id;
  final String name;
  final String? logoUrl;

  const TransportCompany({required this.id, required this.name, this.logoUrl});
}

class BusRoute {
  final String id;
  final String companyId;
  final String name;
  final List<Stop> stops;

  const BusRoute({
    required this.id,
    required this.companyId,
    required this.name,
    required this.stops,
  });

  /// The road path for this stop sequence if one has been generated,
  /// otherwise straight lines from stop to stop.
  List<LatLng> get polyline =>
      roadPaths[stops
          .map((stop) => stop.name.trim().toLowerCase())
          .join('|')] ??
      stops.map((stop) => stop.location).toList(growable: false);
}

/// A route + fare quote returned after calling the Directions API and
/// applying the fare table stored in Firestore.
class RouteQuote {
  final String routeLabel; // e.g. "Route A-102"
  final int fareTaka;
  final int etaMinutes;
  final List<JourneyStop> stops;
  final List<LatLng> polyline;

  const RouteQuote({
    required this.routeLabel,
    required this.fareTaka,
    required this.etaMinutes,
    required this.stops,
    required this.polyline,
  });
}

class JourneyStop {
  final String name;
  final String? time;
  final String? note;
  const JourneyStop({required this.name, this.time, this.note});
}

/// A live bus in service, crowdsourced from an operator's device.
class LiveBus {
  final String id;
  final String routeId;
  final String plateNumber;
  final String driverName;
  final double rating;
  final LatLng position;
  final String nextStopName;
  final int stopsRemaining;
  final String companyId;
  final String companyName;
  final String driverUid;
  final String? photoUrl;
  final bool onRoute;
  final double progress;
  final DateTime? updatedAt;

  const LiveBus({
    this.id = '',
    required this.routeId,
    required this.plateNumber,
    required this.driverName,
    required this.rating,
    required this.position,
    required this.nextStopName,
    required this.stopsRemaining,
    this.companyId = '',
    this.companyName = '',
    this.driverUid = '',
    this.photoUrl,
    this.onRoute = true,
    this.progress = 0,
    this.updatedAt,
  });

  factory LiveBus.fromMap(String id, Map<Object?, Object?> data) {
    final bus = tryParse(id, data);
    if (bus == null) {
      throw const FormatException(
        'A live bus must include latitude and longitude.',
      );
    }
    return bus;
  }

  static LiveBus? tryParse(String id, Map<Object?, Object?> data) {
    final latitude = (data['latitude'] as num?)?.toDouble();
    final longitude = (data['longitude'] as num?)?.toDouble();
    if (latitude == null || longitude == null) return null;

    return LiveBus(
      id: id,
      routeId: data['routeId'] as String? ?? '',
      plateNumber: data['plateNumber'] as String? ?? id,
      driverName: data['driverName'] as String? ?? 'Bus operator',
      rating: (data['rating'] as num?)?.toDouble() ?? 0,
      position: LatLng(latitude, longitude),
      nextStopName: data['nextStopName'] as String? ?? 'Updating',
      stopsRemaining: (data['stopsRemaining'] as num?)?.toInt() ?? 0,
      companyId: data['companyId'] as String? ?? '',
      companyName: data['companyName'] as String? ?? '',
      driverUid: data['driverUid'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      onRoute: data['onRoute'] as bool? ?? true,
      progress: (data['progress'] as num?)?.toDouble() ?? 0,
      updatedAt: _parseUpdatedAt(data['updatedAt']),
    );
  }

  static DateTime? _parseUpdatedAt(Object? value) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  // TODO(api): live position should come from a Firestore stream:
  // FirebaseFirestore.instance.collection('live_buses').doc(busId).snapshots()
  // updated by the operator app roughly every 10-15 seconds.
}

class SharedRider {
  final String uid;
  final String name;
  final String? photoUrl;
  final LatLng position;
  final DateTime? updatedAt;
  final bool iSharedBack;

  const SharedRider({
    required this.uid,
    required this.name,
    this.photoUrl,
    required this.position,
    this.updatedAt,
    required this.iSharedBack,
  });

  bool get isMutual => iSharedBack;
}

class SavedContact {
  final String uid;
  final String email;
  final String name;
  final String? photoUrl;

  const SavedContact({
    required this.uid,
    required this.email,
    required this.name,
    this.photoUrl,
  });

  factory SavedContact.fromMap(String uid, Map<Object?, Object?> data) {
    return SavedContact(
      uid: uid,
      email: data['email'] as String? ?? '',
      name: data['name'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
    );
  }

  Map<String, Object?> toMap() => {
    'email': email,
    'name': name,
    'photoUrl': photoUrl,
  };
}

class ChatThread {
  final String id;
  final String name;
  final String lastMessage;
  final String timestamp;
  final String? avatarUrl;
  final String? peerUid;
  final bool isUnread;

  const ChatThread({
    required this.id,
    required this.name,
    required this.lastMessage,
    required this.timestamp,
    this.avatarUrl,
    this.peerUid,
    this.isUnread = false,
  });
}

class ChatMessage {
  final String text;
  final bool isMe;
  final String timestamp;

  const ChatMessage({
    required this.text,
    required this.isMe,
    required this.timestamp,
  });
}

class TripHistoryItem {
  final String routeLabel;
  final String date;
  final int fareTaka;
  final double? ratingGiven;

  const TripHistoryItem({
    required this.routeLabel,
    required this.date,
    required this.fareTaka,
    this.ratingGiven,
  });
}

class AppNotification {
  final String title;
  final String body;
  final String timestamp;
  final NotificationType type;

  const AppNotification({
    required this.title,
    required this.body,
    required this.timestamp,
    required this.type,
  });
}

enum NotificationType { busArriving, fareChange, message, alert }
