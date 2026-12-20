import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import '../services/destination_service.dart';
import '../services/directions_service.dart';
import '../services/fare_calculator.dart';
import '../services/live_tracking_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_markers.dart';

class RouteFareDetailsScreen extends StatefulWidget {
  final DirectionsService directionsService;
  final DestinationService destinationService;
  final LiveTrackingService trackingService;
  const RouteFareDetailsScreen({
    super.key,
    required this.directionsService,
    required this.destinationService,
    required this.trackingService,
  });

  @override
  State<RouteFareDetailsScreen> createState() => _RouteFareDetailsScreenState();
}

class _RouteFareDetailsScreenState extends State<RouteFareDetailsScreen> {
  static const _myLocation = '__my_location__';

  bool _loading = true;
  String? _error;
  LatLng? _position;
  List<String> _boardingStops = [];
  String? _origin; // _myLocation or a stop name
  List<TripOption> _options = [];
  int _selected = 0;

  String? get _destination => widget.destinationService.destinationName;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<LatLng?> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        return LatLng(position.latitude, position.longitude);
      } catch (_) {
        final last = await Geolocator.getLastKnownPosition();
        return last == null ? null : LatLng(last.latitude, last.longitude);
      }
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final destination = _destination;
    if (destination == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _position ??= await _locate();
      _boardingStops = await widget.directionsService.boardingStops(
        destination,
      );
      _origin ??= _position != null ? _myLocation : null;
      await _plan();
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load bus routes: $error';
        });
      }
    }
  }

  Future<void> _plan() async {
    final destination = _destination;
    final origin = _origin;
    var options = <TripOption>[];
    if (destination != null && origin != null) {
      options = await widget.directionsService.plan(
        destinationName: destination,
        origin: origin == _myLocation ? _position : null,
        originStopName: origin == _myLocation ? null : origin,
      );
    }
    if (!mounted) return;
    setState(() {
      _options = options;
      _selected = 0;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final destination = _destination;
    return Scaffold(
      appBar: AppBar(title: Text(destination ?? 'Route details')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : destination == null
          ? _Message(
              text: 'Choose a destination first.',
              action: 'Search destination',
              onPressed: () => context.goNamed('search'),
            )
          : _error != null
          ? _Message(text: _error!, action: 'Try again', onPressed: _load)
          : _buildPlan(destination),
    );
  }

  Widget _buildPlan(String destination) {
    final origin = _origin;
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: DropdownButtonFormField<String>(
            initialValue: origin,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Starting from',
              prefixIcon: Icon(Icons.trip_origin),
            ),
            hint: const Text('Choose where you will board'),
            items: [
              if (_position != null)
                const DropdownMenuItem(
                  value: _myLocation,
                  child: Text('My location'),
                ),
              for (final name in _boardingStops)
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (value) {
              _origin = value;
              _plan();
            },
          ),
        ),
        if (_position == null && origin == null)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Text(
              'We could not get your location. Choose the stop nearest to you.',
            ),
          )
        else if (_options.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'No bus in our list goes from here to $destination.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          )
        else ...[
          _optionPicker(),
          _OptionDetails(
            option: _options[_selected],
            trackingService: widget.trackingService,
            userPosition: origin == _myLocation ? _position : null,
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: ElevatedButton.icon(
              onPressed: () => context.goNamed('home'),
              icon: const Icon(Icons.map_outlined),
              label: const Text('See live buses on the map'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _optionPicker() {
    if (_options.length < 2) return const SizedBox(height: AppSpacing.sm);
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(AppSpacing.sm),
        itemCount: _options.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final option = _options[index];
          return ChoiceChip(
            selected: index == _selected,
            label: Text('${option.busNames}  ৳${option.fareTaka}'),
            onSelected: (_) => setState(() => _selected = index),
          );
        },
      ),
    );
  }
}

class _OptionDetails extends StatelessWidget {
  final TripOption option;
  final LiveTrackingService trackingService;
  final LatLng? userPosition;
  const _OptionDetails({
    required this.option,
    required this.trackingService,
    required this.userPosition,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final journey = option.journey;
    final km = option.distanceMeters / 1000;
    final minibus = option.route.minibus;
    final rate = minibus ? FareRates.minibusPerKm : FareRates.busPerKm;
    final minimum = minibus ? FareRates.minibusMinimum : FareRates.busMinimum;
    final boardPoint = option.boardStop.location;
    final points = [
      ...journey.map((stop) => stop.location),
      ?userPosition,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 240,
          child: StreamBuilder<Map<String, LiveBus>>(
            stream: trackingService.watchNearbyBuses(),
            builder: (context, snapshot) {
              final live = (snapshot.data?.values ?? const <LiveBus>[])
                  .where((bus) => option.routeIds.contains(bus.routeId))
                  .toList();
              return FlutterMap(
                key: ValueKey('${option.route.id}-${option.boardIndex}'),
                options: MapOptions(
                  initialCenter: boardPoint,
                  initialZoom: 13,
                  initialCameraFit: CameraFit.bounds(
                    bounds: LatLngBounds.fromPoints(points),
                    padding: const EdgeInsets.all(40),
                    maxZoom: 16,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.routepath.app',
                  ),
                  MarkerLayer(
                    markers: [
                      for (final stop in journey)
                        Marker(
                          point: stop.location,
                          width: 12,
                          height: 12,
                          child: const StopDot(),
                        ),
                      Marker(
                        point: boardPoint,
                        width: 36,
                        height: 36,
                        child: const Icon(
                          Icons.trip_origin,
                          color: AppColors.primary,
                          size: 28,
                        ),
                      ),
                      Marker(
                        point: option.destinationStop.location,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_on,
                          color: AppColors.error,
                          size: 36,
                        ),
                      ),
                      if (userPosition != null)
                        Marker(
                          point: userPosition!,
                          width: 24,
                          height: 24,
                          child: const Icon(
                            Icons.person_pin_circle,
                            color: AppColors.secondary,
                          ),
                        ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      for (final bus in live)
                        Marker(
                          point: bus.position,
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.directions_bus,
                            color: AppColors.tertiary,
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        Container(
          width: double.infinity,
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
                      Text('ESTIMATED FARE', style: theme.textTheme.labelSmall),
                      Text(
                        '৳${option.fareTaka}',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('DISTANCE', style: theme.textTheme.labelSmall),
                      Text(
                        '${km.toStringAsFixed(1)} km',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  Chip(
                    label: Text(option.busNames),
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  ),
                  if (option.companyNames.isNotEmpty)
                    Chip(label: Text(option.companyNames)),
                  Chip(label: Text('${journey.length - 1} stops')),
                  if (userPosition != null)
                    Chip(label: Text('${option.walkMinutes} min walk')),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Official estimate: ${km.toStringAsFixed(1)} km × '
                '৳${rate.toStringAsFixed(2)} per km '
                '(${minibus ? 'minibus' : 'city bus'}, minimum ৳$minimum), '
                'government rates from ${FareRates.effectiveFrom}. '
                'The distance follows the stops, so the fare you are asked '
                'to pay may differ.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text('Journey stops', style: theme.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            children: [
              for (final entry in journey.asMap().entries)
                _JourneyRow(
                  name: entry.value.name,
                  note: entry.key == 0
                      ? 'Board here'
                      : entry.key == journey.length - 1
                      ? 'Get off here'
                      : null,
                  isFirst: entry.key == 0,
                  isLast: entry.key == journey.length - 1,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _JourneyRow extends StatelessWidget {
  final String name;
  final String? note;
  final bool isFirst;
  final bool isLast;
  const _JourneyRow({
    required this.name,
    required this.note,
    required this.isFirst,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                    : isLast
                    ? AppColors.error
                    : AppColors.outlineVariant,
              ),
            ),
            if (!isLast)
              Container(width: 1, height: 36, color: AppColors.outlineVariant),
          ],
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.labelLarge?.copyWith(fontSize: 15),
                ),
                if (note != null)
                  Text(note!, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onPressed;
  const _Message({
    required this.text,
    required this.action,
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
            ElevatedButton(onPressed: onPressed, child: const Text(action)),
          ],
        ),
      ),
    );
  }
}
