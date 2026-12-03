import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/activity_service.dart';
import '../theme/app_theme.dart';
import '../widgets/rider_app_bar.dart';
import '../widgets/rider_bottom_nav.dart';

class ActivityHistoryScreen extends StatefulWidget {
  final ActivityService activityService;
  final bool showTrack;
  final bool showMessages;
  const ActivityHistoryScreen({
    super.key,
    required this.activityService,
    this.showTrack = true,
    this.showMessages = true,
  });

  @override
  State<ActivityHistoryScreen> createState() => _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends State<ActivityHistoryScreen> {
  List<TripHistoryItem> _trips = [];

  @override
  void initState() {
    super.initState();
    widget.activityService.getHistory().then((t) {
      if (mounted) setState(() => _trips = t);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const RiderAppBar(titleOverride: 'Activity'),
      bottomNavigationBar: RiderBottomNav(
        currentIndex: widget.showTrack
            ? (widget.showMessages ? 3 : 2)
            : (widget.showMessages ? 2 : 1),
        showTrack: widget.showTrack,
        showMessages: widget.showMessages,
      ),
      body: _trips.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: _trips.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final trip = _trips[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(
                              AppRadius.button,
                            ),
                          ),
                          child: const Icon(
                            Icons.directions_bus,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trip.routeLabel,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(fontSize: 15),
                              ),
                              Text(
                                trip.date,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '৳${trip.fareTaka}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            if (trip.ratingGiven != null)
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    size: 13,
                                    color: AppColors.tertiaryContainer,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${trip.ratingGiven}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
