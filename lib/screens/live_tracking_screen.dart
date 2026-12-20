import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import '../services/destination_service.dart';
import '../services/directions_service.dart';
import '../services/live_tracking_service.dart';
import '../services/stop_catalog.dart';
import '../theme/app_theme.dart';
import '../utils/locate.dart';
import '../widgets/rider_app_bar.dart';
import '../widgets/rider_bottom_nav.dart';

/// Within this distance of the rider, a bus that is sharing its location is
/// shown as "live" and nearby.
const double _nearbyMeters = 300;

/// What a rider can take: which companies and buses go to the destination,
/// and which of them are sharing a live location close by.
class LiveTrackingScreen extends StatefulWidget {
  final LiveTrackingService trackingService;
  final DirectionsService directionsService;
  final DestinationService destinationService;
  const LiveTrackingScreen({
    super.key,
    required this.trackingService,
    required this.directionsService,
    required this.destinationService,
  });

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _CompanyEntry {
  final String company;
  final List<String> busNames = [];
  final Set<String> routeIds = {};
  final Set<String> companyIds = {};
  TripOption? option; // Best option, when the rider's position is known.
  _CompanyEntry(this.company);
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  bool _loading = true;
  String? _error;
  LatLng? _position;
  List<_CompanyEntry> _companies = [];

  String? get _destination => widget.destinationService.destinationName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _position = await currentLatLng();
      final destination = _destination;
      final entries = <String, _CompanyEntry>{};
      void add(CatalogRoute route, [TripOption? option]) {
        final name = route.companyName.isEmpty ? 'Bus' : route.companyName;
        final entry = entries.putIfAbsent(name, () => _CompanyEntry(name));
        if (!entry.busNames.contains(route.busName)) {
          entry.busNames.add(route.busName);
        }
        entry.routeIds.add(route.id);
        entry.companyIds.add(route.companyId);
        if (option != null &&
            (entry.option == null ||
                option.walkMeters < entry.option!.walkMeters)) {
          entry.option = option;
        }
      }

      if (destination != null) {
        // Companies that go from near the rider to the destination.
        if (_position != null) {
          final options = await widget.directionsService.plan(
            destinationName: destination,
            origin: _position,
          );
          for (final option in options) {
            for (final route in option.routes) {
              add(route, option);
            }
          }
        }
        // Without a position, list every company that reaches it.
        if (_position == null) {
          for (final route in await widget.directionsService.routesServing(
            destination,
          )) {
            add(route);
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _companies = entries.values.toList()
          ..sort((a, b) => a.company.compareTo(b.company));
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load bus routes: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final destination = _destination;
    return Scaffold(
      appBar: const RiderAppBar(),
      bottomNavigationBar: const RiderBottomNav(currentIndex: 1),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _Notice(
              text: _error!,
              action: 'Try again',
              icon: Icons.refresh,
              onPressed: _load,
            )
          : destination == null
          ? _Notice(
              text: 'Choose a destination to see which bus companies go there.',
              action: 'Search destination',
              icon: Icons.search,
              onPressed: () => context.goNamed('search'),
            )
          : _companies.isEmpty
          ? _Notice(
              text: _position == null
                  ? 'No bus company in our list goes to $destination.'
                  : 'No bus in our list stops within 500 m of you and goes to $destination.',
              action: 'Change destination',
              icon: Icons.search,
              onPressed: () => context.goNamed('search'),
            )
          : _buildList(destination),
    );
  }

  Widget _buildList(String destination) {
    return StreamBuilder<Map<String, LiveBus>>(
      stream: widget.trackingService.watchNearbyBuses(),
      builder: (context, snapshot) {
        final live = snapshot.data?.values.toList() ?? const <LiveBus>[];
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(
                _position == null
                    ? 'Buses to $destination'
                    : 'Buses from near you to $destination',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (_position == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'Turn on location to see which bus is closest to you.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in _companies)
                _CompanyCard(
                  entry: entry,
                  nearby: _nearbyFor(entry, live),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Live buses of this company's routes that are within 300 m of the rider.
  List<({LiveBus bus, double meters})> _nearbyFor(
    _CompanyEntry entry,
    List<LiveBus> live,
  ) {
    final position = _position;
    if (position == null) return const [];
    final result = <({LiveBus bus, double meters})>[];
    for (final bus in live) {
      final matches = entry.routeIds.contains(bus.routeId) ||
          (bus.routeId.isEmpty && entry.companyIds.contains(bus.companyId));
      if (!matches) continue;
      final meters = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        bus.position.latitude,
        bus.position.longitude,
      );
      if (meters <= _nearbyMeters) result.add((bus: bus, meters: meters));
    }
    result.sort((a, b) => a.meters.compareTo(b.meters));
    return result;
  }
}

class _CompanyCard extends StatelessWidget {
  final _CompanyEntry entry;
  final List<({LiveBus bus, double meters})> nearby;
  const _CompanyCard({required this.entry, required this.nearby});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final option = entry.option;
    final isLive = nearby.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.directions_bus, color: AppColors.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    entry.company,
                    style: theme.textTheme.labelLarge?.copyWith(fontSize: 16),
                  ),
                ),
                Chip(
                  avatar: Icon(
                    isLive ? Icons.circle : Icons.circle_outlined,
                    size: 12,
                    color: isLive ? AppColors.secondary : AppColors.outline,
                  ),
                  label: Text(isLive ? 'Live nearby' : 'Not sharing nearby'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(entry.busNames.join(', '), style: theme.textTheme.bodyMedium),
            if (option != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Board at ${option.boardStop.name} '
                '(${option.walkMeters.round()} m from you)',
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                'Get off at ${option.destinationStop.name} · '
                '${option.journey.length - 1} stops · '
                'about ৳${option.fareTaka}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            for (final item in nearby.take(2)) ...[
              const Divider(height: AppSpacing.lg),
              Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.surfaceContainer,
                    child: Icon(Icons.person, size: 20),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.bus.driverName,
                          style: theme.textTheme.labelLarge,
                        ),
                        Text(
                          '${item.meters.round()} m away · '
                          'next stop ${item.bus.nextStopName}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            if (isLive) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => context.goNamed('home'),
                icon: const Icon(Icons.map_outlined),
                label: const Text('See on map'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  final String action;
  final IconData icon;
  final VoidCallback onPressed;
  const _Notice({
    required this.text,
    required this.action,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}
