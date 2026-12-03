import '../models/models.dart';

/// TODO(api): query FirebaseFirestore.instance.collection('trips')
///   .where('userId', isEqualTo: uid).orderBy('date', descending: true)
class ActivityService {
  Future<List<TripHistoryItem>> getHistory() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return const [
      TripHistoryItem(routeLabel: 'Route A-102 - Mirpur to Farmgate', date: 'Aug 14', fareTaka: 40, ratingGiven: 5),
      TripHistoryItem(routeLabel: 'Route C-08 - Gulshan to Banani', date: 'Aug 12', fareTaka: 25, ratingGiven: 4),
    ];
  }

  Future<void> submitRating({
    required String tripId,
    required double stars,
    String? comment,
  }) async {
    // TODO(api): write to trips/{tripId} and update the driver/bus's
    // aggregate rating (a Cloud Function that recomputes the average on
    // write is the clean way to do this, but a client-side transaction
    // works fine for a thesis-scale app).
  }
}
