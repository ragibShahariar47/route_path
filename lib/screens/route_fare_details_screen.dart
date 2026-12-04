import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../models/models.dart';
import '../services/directions_service.dart';
import '../services/live_tracking_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_markers.dart';

class RouteFareDetailsScreen extends StatefulWidget {
  final DirectionsService directionsService;
  final LiveTrackingService trackingService;
  const RouteFareDetailsScreen({
    super.key,
    required this.directionsService,
    required this.trackingService,
  });

  @override
  State<RouteFareDetailsScreen> createState() => _RouteFareDetailsScreenState();
}

class _RouteFareDetailsScreenState extends State<RouteFareDetailsScreen> {
  RouteQuote? _quote;

  @override
  void initState() {
    super.initState();
    // TODO(api): pass the real origin/destination LatLng chosen in
    // destination_search_screen.dart through route arguments instead of
    // this placeholder pair.
    widget.directionsService
        .getRouteQuote(
          origin: const LatLng(23.8103, 90.4125),
          destination: const LatLng(23.7808, 90.4194),
        )
        .then((q) {
          if (mounted) setState(() => _quote = q);
        });
  }

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Route details'),
        actions: [IconButton(icon: const Icon(Icons.share), onPressed: () {})],
      ),
      body: quote == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                SizedBox(
                  height: 240,
                  child: StreamBuilder<Map<String, LiveBus>>(
                    stream: widget.trackingService.watchNearbyBuses(),
                    builder: (context, snapshot) {
                      final buses =
                          snapshot.data?.values.toList() ?? const <LiveBus>[];
                      return FutureBuilder<List<List<LatLng>>>(
                        future: Future.wait(
                          buses.map(
                            (bus) async =>
                                (await widget.trackingService.getRouteStops(
                                  bus.routeId,
                                )).map((stop) => stop.location).toList(),
                          ),
                        ),
                        builder: (context, routesSnapshot) => FlutterMap(
                          options: MapOptions(
                            initialCenter: quote.polyline.first,
                            initialZoom: 13,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.routepath.app',
                            ),
                            MarkerLayer(
                              markers: [
                                for (final points
                                    in routesSnapshot.data ??
                                        const <List<LatLng>>[])
                                  for (final point in points)
                                    Marker(
                                      point: point,
                                      width: 12,
                                      height: 12,
                                      child: const StopDot(),
                                    ),
                              ],
                            ),
                            MarkerLayer(
                              markers: buses
                                  .map(
                                    (bus) => Marker(
                                      point: bus.position,
                                      width: 40,
                                      height: 40,
                                      child: const Icon(
                                        Icons.directions_bus,
                                        color: AppColors.tertiary,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  margin: const EdgeInsets.all(AppSpacing.md),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ESTIMATED FARE',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              Text(
                                '৳${quote.fareTaka}',
                                style: Theme.of(context).textTheme.headlineLarge
                                    ?.copyWith(color: AppColors.primary),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'TIME',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              Text(
                                '${quote.etaMinutes} min',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Chip(
                            label: Text(quote.routeLabel),
                            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          const Chip(label: Text('2 min walk')),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Text(
                    'Journey stops',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Column(
                    children: quote.stops.asMap().entries.map((entry) {
                      final isFirst = entry.key == 0;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isFirst
                                      ? AppColors.primary
                                      : AppColors.outlineVariant,
                                ),
                              ),
                              if (entry.key != quote.stops.length - 1)
                                Container(
                                  width: 1,
                                  height: 36,
                                  color: AppColors.outlineVariant,
                                ),
                            ],
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (entry.value.time != null)
                                    Text(
                                      entry.value.time!,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                  Text(
                                    entry.value.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(fontSize: 15),
                                  ),
                                  if (entry.value.note != null)
                                    Text(
                                      entry.value.note!,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: ElevatedButton.icon(
                    onPressed: () => context.goNamed('live-tracking'),
                    icon: const Icon(Icons.search),
                    label: const Text('Find a bus'),
                  ),
                ),
              ],
            ),
    );
  }
}
