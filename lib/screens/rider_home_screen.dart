import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart' hide RouteMatch;
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:latlong2/latlong.dart';

import 'dart:async';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/company_service.dart';
import '../services/contacts_service.dart';
import '../services/destination_service.dart';
import '../services/live_tracking_service.dart';
import '../services/places_service.dart';
import '../theme/app_theme.dart';
import '../utils/geo_utils.dart';
import '../widgets/map_markers.dart';
import '../widgets/rider_app_bar.dart';
import '../widgets/rider_bottom_nav.dart';
import '../widgets/share_with_rider_dialog.dart';

class RiderHomeScreen extends StatefulWidget {
  final PlacesService placesService;
  final LiveTrackingService trackingService;
  final CompanyService companyService;
  final DestinationService destinationService;
  final ContactsService contactsService;
  final ChatService chatService;
  final AuthService? authService;
  const RiderHomeScreen({
    super.key,
    required this.placesService,
    required this.trackingService,
    required this.companyService,
    required this.destinationService,
    required this.contactsService,
    required this.chatService,
    this.authService,
  });

  @override
  State<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends State<RiderHomeScreen> {
  // TODO(api): replace with the rider's real position from geolocator:
  //   final pos = await Geolocator.getCurrentPosition();
  static const _dhaka = LatLng(23.8103, 90.4125);
  static const _routeColors = [
    AppColors.primary,
    AppColors.secondary,
    AppColors.tertiaryContainer,
    AppColors.error,
    Color(0xFF6750A4),
    Color(0xFF006874),
  ];
  final _mapController = MapController();

  List<Stop> _nearbyStops = [];
  List<Stop> _routeStops = [];
  Map<String, LiveBus> _liveBuses = {};
  List<LiveBus> _allBuses = [];
  List<LiveBus> _visibleBuses = [];
  List<BusRoute> _riderRoutes = [];
  List<BusRoute> _registeredRiderRoutes = [];
  List<BusRoute> _riderBusRoutes = [];
  List<BusRoute> _companyRoutes = [];
  List<BusRoute> _registeredCompanyRoutes = [];
  List<BusRoute> _busCompanyRoutes = [];
  List<LiveBus> _companyBuses = [];
  List<SharedRider> _sharedRiders = [];
  Map<String, String?> _companyLogos = {};
  LatLng? _riderLocation;
  StreamSubscription<Position>? _operatorLocationSubscription;
  StreamSubscription<Position>? _riderLocationSubscription;
  StreamSubscription<Position>? _sharingLocationSubscription;
  StreamSubscription<List<LiveBus>>? _liveBusSubscription;
  StreamSubscription<List<TransportBus>>? _riderBusDefinitionsSubscription;
  StreamSubscription<List<TransportCompany>>? _companiesSubscription;
  StreamSubscription<List<BusRoute>>? _companyRoutesSubscription;
  StreamSubscription<List<TransportBus>>? _transportBusDefinitionsSubscription;
  StreamSubscription<List<LiveBus>>? _companyBusesSubscription;
  StreamSubscription<List<SharedRider>>? _sharedRidersSubscription;
  LatLng? _operatorLocation;
  bool _operatorSharing = false;
  bool _operatorConnecting = false;
  Timer? _operatorHeartbeat;
  bool _riderSharing = false;
  bool _didFitCompanyRoutes = false;
  int _busRouteLoadGeneration = 0;
  int _riderRouteLoadGeneration = 0;
  String? _lastUnresolvedRouteWarning;

  bool get _isTransport => widget.authService?.isTransport ?? false;
  bool get _isRider => widget.authService?.isRider ?? !_isTransport;
  String? get _companyId => widget.authService?.transportCompanyId;
  String get _driverUid => widget.authService?.user?.uid ?? '';

  @override
  void initState() {
    super.initState();
    if (_isTransport) {
      _initializeTransporter();
    } else if (_isRider) {
      widget.destinationService.addListener(_onDestinationChanged);
      _initializeRider();
    }
  }

  void _initializeRider() {
    _loadRiderLocation();
    widget.placesService.getNearbyStops(_dhaka).then((stops) {
      if (mounted) setState(() => _nearbyStops = stops);
    });
    final routeId = widget.authService?.transportRouteId;
    final selectedStops =
        widget.authService?.transportStops ?? const <String>[];
    final routeFuture = routeId == null || routeId.isEmpty
        ? widget.placesService.getRouteStops(selectedStops)
        : widget.trackingService.getRouteStops(routeId);
    routeFuture.then((stops) {
      if (mounted) setState(() => _routeStops = stops);
    });
    unawaited(_loadRiderStructuredRoutes());
    _riderBusDefinitionsSubscription = widget.companyService
        .watchBuses()
        .listen(
          _loadRiderBusRoutes,
          onError: (Object error) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Could not load bus routes: $error')),
              );
            }
          },
        );
    _liveBusSubscription = widget.trackingService.watchAllBuses().listen(
      (buses) {
        if (!mounted) return;
        setState(() {
          _allBuses = buses;
          _liveBuses = {for (final bus in buses) bus.id: bus};
          _updateVisibleBuses();
        });
      },
      onError: (Object error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not load nearby buses: $error')),
          );
        }
      },
    );
    final myUid = widget.authService?.user?.uid;
    if (myUid != null) {
      _sharedRidersSubscription = widget.trackingService
          .watchSharedRiders(myUid)
          .listen(
            (riders) {
              if (mounted) setState(() => _sharedRiders = riders);
            },
            onError: (Object error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not load shared riders: $error'),
                  ),
                );
              }
            },
          );
    }
    _companiesSubscription = widget.companyService.watchCompanies().listen(
      (companies) {
        if (mounted) {
          setState(() {
            _companyLogos = {
              for (final company in companies) company.id: company.logoUrl,
            };
          });
        }
      },
      onError: (Object error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not load company logos: $error')),
          );
        }
      },
    );
  }

  void _onDestinationChanged() {
    if (!mounted) return;
    setState(_updateVisibleBuses);
  }

  void _updateVisibleBuses() {
    final position = _riderLocation;
    _visibleBuses = position == null
        ? <LiveBus>[]
        : LiveTrackingService.filterBusesForRider(
            _allBuses,
            position,
            radiusMeters: 300,
            destinationMatch: widget.destinationService.busMatches,
          );
  }

  List<BusRoute> get _nearbyRiderRoutes {
    final location = _riderLocation;
    if (location == null) return const [];
    return _riderRoutes
        .where(
          (route) =>
              route.polyline.length >= 2 &&
              distanceToPolylineMeters(location, route.polyline) <= 300,
        )
        .toList(growable: false);
  }

  Future<bool> _requestLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Turn on Location Services and try again.'),
          ),
        );
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Location permission is needed to show your position.',
            ),
          ),
        );
      }
      return false;
    }
    return true;
  }

  Future<Position> _getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } on TimeoutException {
      final lastPosition = await Geolocator.getLastKnownPosition();
      if (lastPosition != null) {
        final age = DateTime.now().difference(lastPosition.timestamp);
        if (!age.isNegative && age <= const Duration(minutes: 2)) {
          return lastPosition;
        }
      }
      throw StateError(
        'No recent GPS fix. On the simulator, set a simulated location and try again.',
      );
    }
  }

  Future<void> _initializeTransporter() async {
    final companyId = _companyId;
    if (companyId != null && companyId.isNotEmpty) {
      _companyRoutesSubscription = widget.companyService
          .watchCompanyRoutes(companyId)
          .listen(
            (routes) {
              if (!mounted) return;
              _registeredCompanyRoutes = routes;
              _refreshCompanyRoutes();
            },
            onError: (Object error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not load company routes: $error'),
                  ),
                );
              }
            },
          );
      _transportBusDefinitionsSubscription = widget.companyService
          .watchBuses()
          .listen(
            _loadCompanyBusRoutes,
            onError: (Object error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not load company bus routes: $error'),
                  ),
                );
              }
            },
          );
      _companyBusesSubscription = widget.trackingService
          .watchCompanyBuses(companyId)
          .listen(
            (buses) {
              if (mounted) setState(() => _companyBuses = buses);
            },
            onError: (Object error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not load company buses: $error'),
                  ),
                );
              }
            },
          );
    }

    if (!await _requestLocationPermission() || !mounted) return;
    try {
      final position = await _getCurrentPosition();
      if (!mounted) return;
      _updateOperatorPosition(position, centerMap: true);
      _operatorLocationSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            _updateOperatorPosition,
            onError: (Object error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not update your location: $error'),
                  ),
                );
              }
            },
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not get your location: $error')),
        );
      }
    }
  }

  Future<void> _loadRiderStructuredRoutes() async {
    try {
      final routes = await widget.companyService.getAllRoutes();
      if (!mounted) return;
      _registeredRiderRoutes = routes;
      _refreshRiderRoutes();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load route polylines: $error')),
        );
      }
    }
  }

  Future<void> _loadRiderBusRoutes(List<TransportBus> buses) async {
    final generation = ++_riderRouteLoadGeneration;
    try {
      final result = await _buildRoutesFromBuses(buses, allCompanies: true);
      if (!mounted || generation != _riderRouteLoadGeneration) return;
      _riderBusRoutes = result.routes;
      _refreshRiderRoutes();
      _showUnresolvedRouteWarning(result.unresolvedStops);
    } catch (error) {
      if (mounted && generation == _riderRouteLoadGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not build nearby bus routes: $error')),
        );
      }
    }
  }

  Future<void> _loadCompanyBusRoutes(List<TransportBus> buses) async {
    final generation = ++_busRouteLoadGeneration;
    try {
      final result = await _buildRoutesFromBuses(buses, allCompanies: false);
      if (!mounted || generation != _busRouteLoadGeneration) return;
      _busCompanyRoutes = result.routes;
      _refreshCompanyRoutes();
      _showUnresolvedRouteWarning(result.unresolvedStops);
    } catch (error) {
      if (mounted && generation == _busRouteLoadGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not build company bus routes: $error')),
        );
      }
    }
  }

  Future<({List<BusRoute> routes, Set<String> unresolvedStops})>
  _buildRoutesFromBuses(
    List<TransportBus> buses, {
    required bool allCompanies,
  }) async {
    final companyId = allCompanies ? null : _companyId;
    final companyName = allCompanies
        ? null
        : widget.authService?.transportCompanyName?.trim().toLowerCase();
    final candidates = <String, ({TransportBus bus, List<String> stops})>{};
    for (final bus in buses) {
      if (!allCompanies) {
        final belongsToCompany =
            (companyId != null && bus.companyId == companyId) ||
            (companyName != null &&
                companyName.isNotEmpty &&
                bus.companyName?.trim().toLowerCase() == companyName);
        if (!belongsToCompany) continue;
        final busId = widget.authService?.transportBusId ?? '';
        if (busId.isNotEmpty && bus.id != busId) continue;
      }

      final names = bus.routeStopNames.length >= 2
          ? bus.routeStopNames
          : bus.stops;
      if (names.length < 2) continue;
      candidates.putIfAbsent(
        _routeStopsKey(names),
        () => (bus: bus, stops: names),
      );
    }

    final routes = <BusRoute>[];
    final unresolvedStops = <String>{};
    for (final candidate in candidates.entries) {
      final names = candidate.value.stops;
      final stops = await widget.placesService.getRouteStops(names);
      if (stops.length != names.length) {
        final resolvedNames = stops
            .map((stop) => _normalizeRouteStop(stop.name))
            .toSet();
        final missing = names
            .where((name) => !resolvedNames.contains(_normalizeRouteStop(name)))
            .toList();
        unresolvedStops.addAll(missing.isEmpty ? names : missing);
        continue;
      }

      final bus = candidate.value.bus;
      routes.add(
        BusRoute(
          id: bus.routeId.isNotEmpty ? bus.routeId : 'bus-${bus.id}',
          companyId: bus.companyId ?? companyId ?? '',
          name: bus.route,
          stops: stops,
        ),
      );
    }
    return (routes: routes, unresolvedStops: unresolvedStops);
  }

  void _showUnresolvedRouteWarning(Set<String> unresolvedStops) {
    if (unresolvedStops.isEmpty) {
      _lastUnresolvedRouteWarning = null;
      return;
    }
    final warning =
        'Could not draw routes because stop coordinates are missing for: '
        '${unresolvedStops.join(', ')}.';
    if (warning != _lastUnresolvedRouteWarning && mounted) {
      _lastUnresolvedRouteWarning = warning;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(warning)));
    }
  }

  String _routeStopsKey(Iterable<String> names) =>
      names.map(_normalizeRouteStop).join('\u0000');

  String _normalizeRouteStop(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  void _refreshCompanyRoutes() {
    // Show only the route of the bus this operator selected.
    final routeId = widget.authService?.transportRouteId ?? '';
    final registered = _registeredCompanyRoutes
        .where((route) => route.id == routeId)
        .toList();
    final routes = registered.isNotEmpty ? registered : _busCompanyRoutes;
    setState(() {
      _companyRoutes = routes;
      _routeStops = _matchingRoute?.route.stops ?? const [];
    });
    _fitCompanyRoutesOnce(routes);
    final location = _operatorLocation;
    if (_operatorSharing && location != null) {
      unawaited(_publishOperatorPosition(location));
    }
  }

  void _refreshRiderRoutes() {
    final routes = <BusRoute>[];
    final seenStopSequences = <String>{};
    for (final route in [..._registeredRiderRoutes, ..._riderBusRoutes]) {
      final key = _routeStopsKey(route.stops.map((stop) => stop.name));
      if (seenStopSequences.add(key)) routes.add(route);
    }
    setState(() => _riderRoutes = routes);
  }

  void _updateOperatorPosition(Position position, {bool centerMap = false}) {
    final location = LatLng(position.latitude, position.longitude);
    if (mounted) {
      setState(() {
        _operatorLocation = location;
        _routeStops = _matchingRoute?.route.stops ?? const [];
      });
    }
    if (centerMap) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mapController.move(location, 15);
      });
    }
  }

  Future<void> _loadRiderLocation() async {
    if (!await _requestLocationPermission() || !mounted) return;
    try {
      final position = await _getCurrentPosition();
      if (!mounted) return;
      _updateRiderPosition(position, centerMap: true);
      _riderLocationSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            (position) => _updateRiderPosition(position),
            onError: (Object error) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not update your location: $error'),
                  ),
                );
              }
            },
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not get your location: $error')),
        );
      }
    }
  }

  void _updateRiderPosition(Position position, {bool centerMap = false}) {
    final location = LatLng(position.latitude, position.longitude);
    if (!mounted) return;
    setState(() {
      _riderLocation = location;
      _updateVisibleBuses();
    });
    if (centerMap) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mapController.move(location, 15);
      });
    }
  }

  void _fitCompanyRoutesOnce(List<BusRoute> routes) {
    if (_didFitCompanyRoutes || routes.isEmpty || _operatorLocation != null) {
      return;
    }
    final points = routes.expand((route) => route.polyline).toList();
    if (points.isEmpty) return;
    _didFitCompanyRoutes = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (points.length == 1) {
        _mapController.move(points.first, 15);
      } else {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
            padding: const EdgeInsets.all(64),
          ),
        );
      }
    });
  }

  Future<bool> _publishOperatorPosition(LatLng position) async {
    final auth = widget.authService;
    final user = auth?.user;
    final companyId = _companyId;
    if (user == null || companyId == null || companyId.isEmpty) return false;
    try {
      await widget.trackingService.pushOperatorLocation(
        driverUid: user.uid,
        driverName:
            auth?.displayName ?? user.email?.split('@').first ?? 'Bus operator',
        photoUrl: auth?.photoUrl,
        companyId: companyId,
        companyName: auth?.transportCompanyName ?? 'Company',
        position: position,
        companyRoutes: _companyRoutes,
      );
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share your location: $error')),
        );
      }
      return false;
    }
  }

  Future<void> _shareAsOperator() async {
    if (_operatorSharing) {
      _operatorHeartbeat?.cancel();
      await _sharingLocationSubscription?.cancel();
      _sharingLocationSubscription = null;
      try {
        if (_driverUid.isNotEmpty) {
          await widget.trackingService.stopOperatorSharing(_driverUid);
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not stop sharing: $error')),
          );
        }
      }
      if (mounted) {
        setState(() => _operatorSharing = false);
      }
      return;
    }

    if (_operatorConnecting) return;
    if (!await _requestLocationPermission() || !mounted) return;
    final companyId = _companyId;
    final companyName =
        widget.authService?.transportCompanyName ?? 'your company';
    if (companyId == null || companyId.isEmpty || _driverUid.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Share your location?'),
        content: Text(
          'Your location will be visible to buses of $companyName and to riders within 300 m while you are on a route.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start sharing'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final user = widget.authService?.user;
    if (user == null) return;
    var currentPosition = _operatorLocation;
    if (currentPosition == null) {
      try {
        final position = await _getCurrentPosition();
        if (!mounted) return;
        _updateOperatorPosition(position, centerMap: true);
        currentPosition = LatLng(position.latitude, position.longitude);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not get your location: $error')),
          );
        }
        return;
      }
    }
    _operatorConnecting = true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Connecting to the server...')),
    );
    final published = await _publishOperatorPosition(currentPosition);
    _operatorConnecting = false;
    if (!mounted) return;
    if (!published) {
      // Drop the write that may still be queued, so it is not sent later.
      unawaited(
        widget.trackingService.stopOperatorSharing(user.uid).catchError((_) {}),
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _operatorSharing = true);
    // Republish while the bus is standing still (no GPS updates then).
    _operatorHeartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
      final location = _operatorLocation;
      if (location != null) unawaited(_publishOperatorPosition(location));
    });
    _sharingLocationSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen(
          (position) => unawaited(
            _publishOperatorPosition(
              LatLng(position.latitude, position.longitude),
            ),
          ),
          onError: (Object error) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Could not share your location: $error'),
                ),
              );
            }
          },
        );
  }

  String get _riderDisplayName {
    final auth = widget.authService;
    return auth?.displayName ?? auth?.user?.email?.split('@').first ?? 'Rider';
  }

  Future<void> _shareWithRider() async {
    final user = widget.authService?.user;
    if (user == null) return;
    if (!await _requestLocationPermission() || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Share your live location with another rider?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final contact = await showShareWithRiderDialog(
      context,
      authService: widget.authService!,
      contactsService: widget.contactsService,
      myUid: user.uid,
    );
    if (contact == null || !mounted) return;

    try {
      if (_riderLocation == null) {
        final position = await _getCurrentPosition();
        if (!mounted) return;
        _updateRiderPosition(position, centerMap: true);
      }
      await widget.trackingService.shareWith(
        ownerUid: user.uid,
        viewerUid: contact.uid,
      );
      if (_sharingLocationSubscription == null) {
        await _publishRiderLocation();
        _sharingLocationSubscription =
            Geolocator.getPositionStream(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: 10,
              ),
            ).listen(
              (position) => _publishRiderPosition(position),
              onError: (Object error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Could not share your location: $error'),
                    ),
                  );
                }
              },
            );
      }
      if (mounted) {
        setState(() => _riderSharing = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sharing with ${contact.email}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not share with ${contact.email}: $error'),
          ),
        );
      }
    }
  }

  Future<void> _publishRiderLocation() async {
    final position = _riderLocation;
    if (position == null) {
      final currentPosition = await _getCurrentPosition();
      if (!mounted) return;
      _updateRiderPosition(currentPosition, centerMap: true);
      await _publishRiderPosition(currentPosition);
      return;
    }
    await widget.trackingService.pushRiderLocation(
      riderId: widget.authService!.user!.uid,
      name: _riderDisplayName,
      photoUrl: widget.authService?.photoUrl,
      position: position,
    );
  }

  Future<void> _publishRiderPosition(Position position) {
    return widget.trackingService.pushRiderLocation(
      riderId: widget.authService!.user!.uid,
      name: _riderDisplayName,
      photoUrl: widget.authService?.photoUrl,
      position: LatLng(position.latitude, position.longitude),
    );
  }

  Future<void> _stopRiderSharing() async {
    final user = widget.authService?.user;
    if (user == null || !_riderSharing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Stop sharing your location?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Stop sharing'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.trackingService.stopRiderSharing(user.uid);
      await _sharingLocationSubscription?.cancel();
      _sharingLocationSubscription = null;
      if (mounted) setState(() => _riderSharing = false);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not stop sharing: $error')),
        );
      }
    }
  }

  String _timeAgo(DateTime? updatedAt) {
    if (updatedAt == null) return 'unknown';
    final difference = DateTime.now().difference(updatedAt);
    if (difference.inSeconds < 60) return 'just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
    if (difference.inHours < 24) return '${difference.inHours} hr ago';
    return '${difference.inDays} days ago';
  }

  Future<void> _showSharedRider(SharedRider rider) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RiderMarker(
                photoUrl: rider.photoUrl,
                name: rider.name,
                highlight: rider.isMutual,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                rider.name,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Last updated ${_timeAgo(rider.updatedAt)}'),
              const SizedBox(height: AppSpacing.md),
              if (rider.isMutual)
                FilledButton.icon(
                  onPressed: () async {
                    try {
                      final threadId = await widget.chatService
                          .startConversation(
                            peerId: rider.uid,
                            peerName: rider.name,
                          );
                      if (!mounted || !sheetContext.mounted) return;
                      Navigator.of(sheetContext).pop();
                      context.goNamed(
                        'chat-thread',
                        queryParameters: {
                          'threadId': threadId,
                          'title': rider.name,
                          'peerPhotoUrl': rider.photoUrl ?? '',
                        },
                      );
                    } catch (error) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Could not open chat: $error'),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.message_outlined),
                  label: const Text('Message'),
                )
              else
                Column(
                  children: [
                    FilledButton(onPressed: null, child: const Text('Message')),
                    Text(
                      'Share your location with ${rider.name} to message them',
                      textAlign: TextAlign.center,
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                  ],
                ),
              if (_riderSharing) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _stopRiderSharing();
                  },
                  child: const Text('Stop sharing'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _operatorHeartbeat?.cancel();
    _operatorLocationSubscription?.cancel();
    _riderLocationSubscription?.cancel();
    _sharingLocationSubscription?.cancel();
    _liveBusSubscription?.cancel();
    _riderBusDefinitionsSubscription?.cancel();
    _companiesSubscription?.cancel();
    _companyRoutesSubscription?.cancel();
    _transportBusDefinitionsSubscription?.cancel();
    _companyBusesSubscription?.cancel();
    _sharedRidersSubscription?.cancel();
    if (_isRider) {
      widget.destinationService.removeListener(_onDestinationChanged);
    }
    super.dispose();
  }

  RouteMatch? get _matchingRoute {
    final location = _operatorLocation;
    if (location == null) return null;
    return nearestRoute(location, _companyRoutes, thresholdMeters: 50);
  }

  List<Stop> get _transporterDisplayStops {
    final route = _matchingRoute?.route;
    if (route == null || route.stops.isEmpty || _operatorLocation == null) {
      return const [];
    }
    var nearestIndex = 0;
    var nearestDistance = double.infinity;
    for (var index = 0; index < route.stops.length; index++) {
      final stop = route.stops[index];
      final distance = Geolocator.distanceBetween(
        _operatorLocation!.latitude,
        _operatorLocation!.longitude,
        stop.location.latitude,
        stop.location.longitude,
      );
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestIndex = index;
      }
    }
    final start = (nearestIndex - 2).clamp(0, route.stops.length - 1);
    final end = (nearestIndex + 1).clamp(0, route.stops.length - 1);
    return route.stops.sublist(start, end + 1);
  }

  List<({LiveBus bus, double delta})> get _aheadBehindBuses {
    final match = _matchingRoute;
    if (match == null) return const [];
    return _companyBuses
        .where(
          (bus) =>
              bus.driverUid != _driverUid &&
              bus.onRoute &&
              bus.routeId == match.route.id,
        )
        .map((bus) => (bus: bus, delta: bus.progress - match.progressMeters))
        .toList()
      ..sort((first, second) => first.delta.compareTo(second.delta));
  }

  List<Stop> get _displayStops {
    if (_isTransport) return _transporterDisplayStops;
    if (_routeStops.isEmpty) return _nearbyStops;
    final busId = widget.authService?.transportBusId;
    final liveBus = busId == null ? null : _liveBuses[busId];
    if (liveBus == null) return _routeStops.take(3).toList();
    var nearestIndex = 0;
    var nearestDistance = double.infinity;
    final distance = const Distance();
    for (var index = 0; index < _routeStops.length; index++) {
      final meters = distance.as(
        LengthUnit.Meter,
        liveBus.position,
        _routeStops[index].location,
      );
      if (meters < nearestDistance) {
        nearestDistance = meters;
        nearestIndex = index;
      }
    }
    final start = (nearestIndex - 2).clamp(0, _routeStops.length - 1);
    final end = (nearestIndex + 1).clamp(0, _routeStops.length - 1);
    return _routeStops.sublist(start, end + 1);
  }

  @override
  Widget build(BuildContext context) {
    final companyName = widget.authService?.transportCompanyName;
    final companyLogoUrl = widget.authService?.transportCompanyLogoUrl;
    return Scaffold(
      appBar: RiderAppBar(
        companyName: _isTransport ? companyName : null,
        companyLogoUrl: _isTransport ? companyLogoUrl : null,
        photoUrl: widget.authService?.photoUrl,
        isSharing: _isTransport ? _operatorSharing : _riderSharing,
        onShare: _isTransport
            ? _shareAsOperator
            : _isRider
            ? _shareWithRider
            : null,
      ),
      bottomNavigationBar: RiderBottomNav(
        currentIndex: 0,
        showTrack: !_isTransport,
        showMessages: !_isTransport,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _isRider
                        ? (_riderLocation ?? _dhaka)
                        : _dhaka,
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.routepath.app',
                    ),
                    const SimpleAttributionWidget(
                      source: Text('OpenStreetMap contributors, OSRM'),
                      alignment: Alignment.centerRight,
                    ),
                    if (_isTransport)
                      PolylineLayer(
                        polylines: [
                          for (final entry in _companyRoutes.asMap().entries)
                            if (entry.value.polyline.length >= 2)
                              Polyline(
                                points: entry.value.polyline,
                                color:
                                    _routeColors[entry.key %
                                        _routeColors.length],
                                strokeWidth: 5,
                              ),
                        ],
                      ),
                    if (_isRider)
                      PolylineLayer(
                        polylines: [
                          for (final entry
                              in _nearbyRiderRoutes.asMap().entries)
                            Polyline(
                              points: entry.value.polyline,
                              color:
                                  _routeColors[entry.key % _routeColors.length],
                              strokeWidth: 4,
                            ),
                        ],
                      ),
                    if (_isTransport)
                      MarkerLayer(
                        markers: [
                          for (final route in _companyRoutes)
                            for (final stop in route.stops)
                              Marker(
                                point: stop.location,
                                width: 12,
                                height: 12,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceContainerLowest,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.primary,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    if (_isRider && _riderLocation != null)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _riderLocation!,
                            radius: 300,
                            useRadiusInMeter: true,
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderColor: AppColors.primary.withValues(
                              alpha: 0.3,
                            ),
                            borderStrokeWidth: 1,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        if (_isTransport)
                          ..._companyBuses
                              .where((bus) => bus.driverUid != _driverUid)
                              .map(
                                (bus) => Marker(
                                  point: bus.position,
                                  width: 52,
                                  height: 52,
                                  child: bus.onRoute
                                      ? BusMarker(
                                          companyLogoUrl: companyLogoUrl,
                                        )
                                      : DriverMarker(
                                          photoUrl: bus.photoUrl,
                                          companyLogoUrl: companyLogoUrl,
                                        ),
                                ),
                              )
                        else
                          ..._visibleBuses.map(
                            (bus) => Marker(
                              point: bus.position,
                              width: 52,
                              height: 52,
                              child: BusMarker(
                                companyLogoUrl: _companyLogos[bus.companyId],
                              ),
                            ),
                          ),
                        if (_isRider)
                          ..._sharedRiders.map(
                            (rider) => Marker(
                              point: rider.position,
                              width: 48,
                              height: 48,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _showSharedRider(rider),
                                child: RiderMarker(
                                  photoUrl: rider.photoUrl,
                                  name: rider.name,
                                  highlight: rider.isMutual,
                                ),
                              ),
                            ),
                          ),
                        if (_isTransport && _operatorLocation != null)
                          Marker(
                            point: _operatorLocation!,
                            width: 52,
                            height: 52,
                            child: _matchingRoute != null
                                ? BusMarker(
                                    companyLogoUrl: companyLogoUrl,
                                    isSelf: true,
                                  )
                                : DriverMarker(
                                    photoUrl: widget.authService?.photoUrl,
                                    companyLogoUrl: companyLogoUrl,
                                    isSelf: true,
                                  ),
                          ),
                        if (_isRider && _riderLocation != null)
                          Marker(
                            point: _riderLocation!,
                            width: 48,
                            height: 48,
                            child: RiderMarker(
                              photoUrl: widget.authService?.photoUrl,
                              name:
                                  widget.authService?.displayName ??
                                  widget.authService?.user?.email
                                      ?.split('@')
                                      .first ??
                                  'Rider',
                              isSelf: true,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isTransport)
            Positioned(
              top: AppSpacing.sm,
              left: AppSpacing.sm,
              child: Material(
                elevation: 3,
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: CompanyBadge(
                    logoUrl: companyLogoUrl,
                    name: companyName ?? 'Company',
                    size: 44,
                  ),
                ),
              ),
            ),
          if (!_isTransport)
            Positioned(
              top: AppSpacing.sm,
              left: AppSpacing.sm,
              right: AppSpacing.sm,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      onTap: () => context.goNamed('search'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.search,
                              color: AppColors.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              'Where to?',
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(color: AppColors.onSurfaceVariant),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.tune,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_isRider && widget.destinationService.hasDestination)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Chip(
                          label: Text(
                            'To: ${widget.destinationService.destinationName}',
                          ),
                          onDeleted: widget.destinationService.clear,
                        ),
                      ),
                    ),
                  if (_isRider && _riderSharing)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: ActionChip(
                          avatar: const Icon(Icons.stop_circle_outlined),
                          label: const Text('Stop sharing'),
                          onPressed: _stopRiderSharing,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          DraggableScrollableSheet(
            initialChildSize: 0.32,
            minChildSize: 0.15,
            maxChildSize: 0.6,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppRadius.bottomSheet),
                  ),
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    if (_isRider) ...[
                      Text(
                        'Buses near you (${_visibleBuses.length})',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ..._visibleBuses.map((bus) {
                        final distanceMeters = _riderLocation == null
                            ? 0.0
                            : Geolocator.distanceBetween(
                                _riderLocation!.latitude,
                                _riderLocation!.longitude,
                                bus.position.latitude,
                                bus.position.longitude,
                              );
                        return Card(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: ListTile(
                            dense: true,
                            title: Text(
                              bus.companyName.isEmpty ? 'Bus' : bus.companyName,
                            ),
                            subtitle: Text('Next stop: ${bus.nextStopName}'),
                            trailing: Text('${distanceMeters.round()} m'),
                          ),
                        );
                      }),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Text(
                      _isTransport ? 'On your route' : 'Nearby stops',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_isTransport)
                      ..._aheadBehindBuses.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.directions_bus,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  entry.bus.driverName,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              ),
                              AheadBehindChip(metersAhead: entry.delta),
                            ],
                          ),
                        ),
                      ),
                    ..._displayStops.asMap().entries.map(
                      (entry) => _StopTile(
                        stop: entry.value,
                        label: _routeStops.isEmpty
                            ? null
                            : entry.key == _displayStops.length - 1
                            ? 'Next stop'
                            : 'Previous stop',
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StopTile extends StatelessWidget {
  final Stop stop;
  final String? label;
  const _StopTile({required this.stop, this.label});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: stop.routeCount > 1
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : AppColors.surfaceContainer,
              child: Icon(
                Icons.directions_bus,
                color: stop.routeCount > 1
                    ? AppColors.primary
                    : AppColors.onSurfaceVariant,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stop.name,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(fontSize: 15),
                  ),
                  if (label != null)
                    Text(
                      label!,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.primary),
                    ),
                  Row(
                    children: [
                      const Icon(
                        Icons.directions_walk,
                        size: 14,
                        color: AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${stop.walkMinutes.toInt()} min walk',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppRadius.chip),
              ),
              child: Text(
                '${stop.routeCount} route${stop.routeCount == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
