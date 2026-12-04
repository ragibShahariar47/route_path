import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import 'live_tracking_service.dart';

/// Owns the operator's live location sharing. It lives for the whole app, so
/// sharing continues while screens change, the phone is locked or another app
/// is open.
class OperatorSharingService extends ChangeNotifier {
  OperatorSharingService(this._trackingService);

  final LiveTrackingService _trackingService;

  StreamSubscription<Position>? _positionSubscription;
  Timer? _heartbeat;
  Future<void>? _inFlight;
  Future<void> Function(LatLng position)? _send;
  List<BusRoute> _routes = const [];
  String? _driverUid;
  int _session = 0;

  bool _isSharing = false;
  bool _isConnecting = false;
  LatLng? _position;
  String? _error;

  bool get isSharing => _isSharing;
  bool get isConnecting => _isConnecting;
  LatLng? get position => _position;

  /// The latest problem while sharing, or null when updates are going through.
  String? get error => _error;

  /// Starts sharing. Throws if the first update cannot reach the server.
  Future<void> start({
    required String driverUid,
    required String driverName,
    required String? photoUrl,
    required String companyId,
    required String companyName,
    required List<BusRoute> companyRoutes,
    required LatLng initialPosition,
  }) async {
    if (_isSharing || _isConnecting) return;
    final session = ++_session;
    _driverUid = driverUid;
    _routes = companyRoutes;
    _position = initialPosition;
    _error = null;
    _isConnecting = true;
    _send = (position) => _trackingService.pushOperatorLocation(
      driverUid: driverUid,
      driverName: driverName,
      photoUrl: photoUrl,
      companyId: companyId,
      companyName: companyName,
      position: position,
      companyRoutes: _routes,
    );
    notifyListeners();

    try {
      final first = _send!(initialPosition);
      _inFlight = first;
      await first;
    } catch (_) {
      if (session == _session) {
        _isConnecting = false;
        _inFlight = null;
        notifyListeners();
        // Drop the write that may still be queued, so it is not sent later.
        unawaited(
          _trackingService.stopOperatorSharing(driverUid).catchError((_) {}),
        );
      }
      rethrow;
    }
    if (session != _session) return; // stopped while connecting
    _inFlight = null;
    _isConnecting = false;
    _isSharing = true;

    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: _backgroundSettings(),
        ).listen(
          (position) {
            _position = LatLng(position.latitude, position.longitude);
            _log('GPS ${position.latitude}, ${position.longitude}');
            notifyListeners();
            unawaited(_publish());
          },
          onError: (Object error) {
            _error = '$error';
            notifyListeners();
          },
        );
    // Republish while the bus is standing still (no GPS updates then).
    _heartbeat = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_publish()),
    );
    notifyListeners();
  }

  /// Stops sharing and removes the live entry. Safe to call when not sharing.
  Future<void> stop() async {
    final driverUid = _driverUid;
    if (driverUid == null) return;
    _session++;
    _isSharing = false;
    _isConnecting = false;
    _driverUid = null;
    _send = null;
    _error = null;
    _heartbeat?.cancel();
    _heartbeat = null;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    await subscription?.cancel();
    notifyListeners();
    // Let a running update finish, so it cannot re-create the entry.
    try {
      await _inFlight;
    } catch (_) {}
    _inFlight = null;
    await _trackingService.stopOperatorSharing(driverUid);
  }

  void updateRoutes(List<BusRoute> routes) {
    if (routes.isEmpty) return;
    _routes = routes;
    if (_isSharing) unawaited(_publish());
  }

  Future<void> _publish() async {
    final send = _send;
    final position = _position;
    // Skip if an update is still running; the next one carries the new position.
    if (!_isSharing || send == null || position == null || _inFlight != null) {
      return;
    }
    final session = _session;
    final request = send(position);
    _inFlight = request;
    String? error;
    try {
      await request;
      _log('sent to Firebase');
    } catch (e) {
      error = '$e';
      _log('send failed: $e');
    }
    if (session != _session) return;
    _inFlight = null;
    if (error != _error) {
      _error = error;
      notifyListeners();
    }
  }

  /// Shows in the `flutter run` terminal whether updates continue in the
  /// background.
  void _log(String message) {
    if (kDebugMode) debugPrint('[sharing ${DateTime.now()}] $message');
  }

  LocationSettings _backgroundSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        // A foreground service keeps updates running in the background.
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'RoutePath is sharing your bus location',
          notificationText: 'Open the app to stop sharing.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );
  }
}
