import '../models/models.dart';

/// TODO(api): for real push notifications, add firebase_messaging and
/// have a Cloud Function write a `notifications` doc (which this screen
/// reads) whenever a bus is close, a fare changes, or a message arrives.
class NotificationsService {
  Future<List<AppNotification>> getNotifications() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return const [
      AppNotification(title: 'Bus arriving soon', body: 'DHK-1234 is 2 stops away from Gulshan 2', timestamp: '2m ago', type: NotificationType.busArriving),
      AppNotification(title: 'New message', body: 'Robert M. sent you a message', timestamp: '5m ago', type: NotificationType.message),
      AppNotification(title: 'Fare updated', body: 'Route A-102 fare changed to Tk 40', timestamp: '1h ago', type: NotificationType.fareChange),
    ];
  }
}
