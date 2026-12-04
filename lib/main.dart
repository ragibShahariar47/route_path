import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:route_path/firebase_options.dart';

import 'services/auth_service.dart';
import 'services/directions_service.dart';
import 'services/places_service.dart';
import 'services/live_tracking_service.dart';
import 'services/operator_sharing_service.dart';
import 'services/chat_service.dart';
import 'services/activity_service.dart';
import 'services/notifications_service.dart';
import 'services/company_service.dart';
import 'services/contacts_service.dart';
import 'services/destination_service.dart';
import 'theme/app_theme.dart';
import 'routes/app_routes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(RoutePathApp(authService: AuthService()));
}

/// Services are constructed once here and threaded down to screens via
/// constructor params, so swapping a mock service for a real
/// Firebase-backed one later is a one-line change per screen.
class RoutePathApp extends StatefulWidget {
  final AuthService authService;
  const RoutePathApp({super.key, required this.authService});

  @override
  State<RoutePathApp> createState() => _RoutePathAppState();
}

class _RoutePathAppState extends State<RoutePathApp> {
  late final DirectionsService _directionsService;
  late final PlacesService _placesService;
  late final LiveTrackingService _trackingService;
  late final OperatorSharingService _operatorSharing;
  late final ChatService _chatService;
  late final ActivityService _activityService;
  late final NotificationsService _notificationsService;
  late final CompanyService _companyService;
  late final ContactsService _contactsService;
  late final DestinationService _destinationService;
  late final AppRoutes _appRoutes;

  @override
  void initState() {
    super.initState();
    _directionsService = DirectionsService();
    _placesService = PlacesService();
    _trackingService = LiveTrackingService();
    _operatorSharing = OperatorSharingService(_trackingService);
    _activityService = ActivityService();
    _notificationsService = NotificationsService();
    _companyService = CompanyService();
    _contactsService = ContactsService();
    _destinationService = DestinationService(_companyService);
    _chatService = ChatService(authService: widget.authService);
    _appRoutes = AppRoutes(
      authService: widget.authService,
      directionsService: _directionsService,
      placesService: _placesService,
      trackingService: _trackingService,
      operatorSharing: _operatorSharing,
      chatService: _chatService,
      activityService: _activityService,
      notificationsService: _notificationsService,
      companyService: _companyService,
      contactsService: _contactsService,
      destinationService: _destinationService,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RoutePath',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _appRoutes.goRouter,
    );
  }
}
