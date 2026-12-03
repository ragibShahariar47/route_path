import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../services/activity_service.dart';
import '../theme/app_theme.dart';

class RateTripScreen extends StatefulWidget {
  final ActivityService activityService;
  const RateTripScreen({super.key, required this.activityService});

  @override
  State<RateTripScreen> createState() => _RateTripScreenState();
}

class _RateTripScreenState extends State<RateTripScreen> {
  double _stars = 0;
  final _commentCtrl = TextEditingController();
  bool _submitting = false;

  Future<void> _submit() async {
    setState(() => _submitting = true);
    await widget.activityService.submitRating(
      tripId: 'trip_1',
      stars: _stars,
      comment: _commentCtrl.text.isEmpty ? null : _commentCtrl.text,
    );
    if (!mounted) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rate your trip')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.lg),
            Text(
              'How was your ride with Robert M.?',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final starIndex = i + 1;
                return IconButton(
                  iconSize: 36,
                  onPressed: () =>
                      setState(() => _stars = starIndex.toDouble()),
                  icon: Icon(
                    _stars >= starIndex ? Icons.star : Icons.star_border,
                    color: AppColors.tertiaryContainer,
                  ),
                );
              }),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _commentCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Add a comment (optional)',
              ),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: _stars == 0 || _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit rating'),
            ),
          ],
        ),
      ),
    );
  }
}
