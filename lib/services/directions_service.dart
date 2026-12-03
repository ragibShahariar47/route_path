import 'package:latlong2/latlong.dart';
import '../models/models.dart';

/// Wraps the Google Directions API call and the app's own fare formula.
/// Currently returns a mock quote so route_fare_details_screen.dart is
/// fully navigable without a live API key.
class DirectionsService {
  /// TODO(api): replace the mock response with a live Google Directions API call
  /// and keep the API key in a secure Firebase config or environment variable,
  /// never in source control.
  Future<RouteQuote> getRouteQuote({
    required LatLng origin,
    required LatLng destination,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return RouteQuote(
      routeLabel: 'Route A-102',
      fareTaka: 40,
      etaMinutes: 25,
      stops: const [
        JourneyStop(
          name: 'Mirpur 10 Circle',
          time: '10:00 AM',
          note: 'Walk 2 min to bus stop',
        ),
        JourneyStop(name: 'Kazipara'),
        JourneyStop(name: 'Shewrapara'),
      ],
      polyline: [origin, destination],
    );
  }
}
