import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import '../services/company_service.dart';
import '../services/live_tracking_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class OperatorDashboardScreen extends StatefulWidget {
  final LiveTrackingService trackingService;
  final CompanyService companyService;
  final AuthService authService;
  const OperatorDashboardScreen({
    super.key,
    required this.trackingService,
    required this.companyService,
    required this.authService,
  });

  @override
  State<OperatorDashboardScreen> createState() =>
      _OperatorDashboardScreenState();
}

class _OperatorDashboardScreenState extends State<OperatorDashboardScreen> {
  bool _sharing = false;
  List<BusRoute> _companyRoutes = const [];
  StreamSubscription<Position>? _locationSubscription;

  Future<void> _toggleSharing(bool value) async {
    if (!value) {
      await _locationSubscription?.cancel();
      _locationSubscription = null;
      final uid = widget.authService.user?.uid;
      if (uid != null) {
        await widget.trackingService.stopOperatorSharing(uid);
      }
      if (mounted) setState(() => _sharing = false);
      return;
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
              'Location permission is required to share live position.',
            ),
          ),
        );
      }
      return;
    }

    final user = widget.authService.user;
    final companyId = widget.authService.transportCompanyId;
    final companyName = widget.authService.transportCompanyName;
    if (user == null || companyId == null || companyName == null) return;
    try {
      _companyRoutes = await widget.companyService.getCompanyRoutes(companyId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load company routes: $error')),
        );
      }
      return;
    }

    final settings = const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );
    _locationSubscription =
        Geolocator.getPositionStream(locationSettings: settings)
            .listen((position) {
              widget.trackingService.pushOperatorLocation(
                driverUid: user.uid,
                driverName:
                    widget.authService.displayName ??
                    user.email?.split('@').first ??
                    'Bus driver',
                photoUrl: widget.authService.photoUrl,
                companyId: companyId,
                companyName: companyName,
                position: LatLng(position.latitude, position.longitude),
                companyRoutes: _companyRoutes,
              );
            });
    if (mounted) setState(() => _sharing = true);
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('RoutePath - Operator')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _sharing ? 'Sharing live location' : 'Not sharing',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _sharing
                                ? 'Riders on your route can see your position'
                                : 'Turn on to broadcast your position to riders',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _sharing,
                      onChanged: _toggleSharing,
                      activeThumbColor: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // TODO(api): real GoogleMap centered on the operator's own
            // position, updated as geolocator emits new coordinates.
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Center(
                  child: Icon(
                    _sharing
                        ? Icons.directions_bus
                        : Icons.directions_bus_outlined,
                    color: _sharing
                        ? AppColors.tertiary
                        : AppColors.onSurfaceVariant,
                    size: 40,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'Route',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        'A-102',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'Trip rating',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.star,
                            size: 18,
                            color: AppColors.tertiaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '4.8',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
