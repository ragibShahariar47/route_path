import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import '../models/models.dart';
import '../services/live_tracking_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_markers.dart';
import '../widgets/rider_app_bar.dart';
import '../widgets/rider_bottom_nav.dart';

class LiveTrackingScreen extends StatefulWidget {
  final LiveTrackingService trackingService;
  const LiveTrackingScreen({super.key, required this.trackingService});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  LiveBus? _bus;
  StreamSubscription<LiveBus>? _busSubscription;
  Timer? _loadingTimer;
  String? _errorMessage;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _watchBus();
  }

  void _watchBus() {
    _busSubscription?.cancel();
    _loadingTimer?.cancel();
    setState(() {
      _bus = null;
      _errorMessage = null;
      _loading = true;
    });
    _loadingTimer = Timer(const Duration(seconds: 8), () {
      if (!mounted || _bus != null) return;
      setState(() {
        _loading = false;
        _errorMessage = 'No live bus is sharing a location right now.';
      });
    });
    _busSubscription = widget.trackingService
        .watchBus('operator-demo-bus')
        .listen(
          (bus) {
            _loadingTimer?.cancel();
            if (mounted) {
              setState(() {
                _bus = bus;
                _loading = false;
                _errorMessage = null;
              });
            }
          },
          onError: (Object error) {
            _loadingTimer?.cancel();
            if (mounted) {
              setState(() {
                _loading = false;
                _errorMessage = 'Live tracking is unavailable right now.';
              });
            }
          },
        );
  }

  @override
  void dispose() {
    _busSubscription?.cancel();
    _loadingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bus = _bus;
    return Scaffold(
      appBar: const RiderAppBar(),
      bottomNavigationBar: const RiderBottomNav(currentIndex: 1),
      body: bus == null
          ? Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage ?? 'No live bus found.'),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _watchBus,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try again'),
                        ),
                      ],
                    ),
            )
          : Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: FutureBuilder(
                        future: widget.trackingService.getRouteStops(
                          bus.routeId,
                        ),
                        builder: (context, snapshot) {
                          final routePoints =
                              snapshot.data
                                  ?.map((stop) => stop.location)
                                  .toList() ??
                              const [];
                          return FlutterMap(
                            options: MapOptions(
                              initialCenter: bus.position,
                              initialZoom: 14,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.routepath.app',
                              ),
                              MarkerLayer(
                                markers: [
                                  for (final point in routePoints)
                                    Marker(
                                      point: point,
                                      width: 12,
                                      height: 12,
                                      child: const StopDot(),
                                    ),
                                ],
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: bus.position,
                                    width: 52,
                                    height: 52,
                                    child: const Icon(
                                      Icons.directions_bus,
                                      color: AppColors.tertiary,
                                      size: 36,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadius.bottomSheet),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.surfaceContainer,
                              child: Icon(Icons.person),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bus.driverName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(fontSize: 16),
                                  ),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.star,
                                        size: 14,
                                        color: AppColors.tertiaryContainer,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        '${bus.rating}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Chip(
                              label: Text(bus.plateNumber),
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.1,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Next stop',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                Text(
                                  bus.nextStopName,
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(fontSize: 15),
                                ),
                              ],
                            ),
                            Text(
                              '${bus.stopsRemaining} stops remaining',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => context.goNamed('chat-thread'),
                                icon: const Icon(Icons.chat_bubble_outline),
                                label: const Text('Chat'),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {},
                                icon: const Icon(Icons.ios_share),
                                label: const Text('Share trip'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
