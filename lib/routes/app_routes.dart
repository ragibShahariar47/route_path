import 'package:go_router/go_router.dart';
import 'package:route_path/screens/route_path_bus_selection_screen.dart';

import '../screens/activity_history_screen.dart';
import '../screens/auth_screen.dart';
import '../screens/chat_thread_screen.dart';
import '../screens/destination_search_screen.dart';
import '../screens/license_entry_screen.dart';
import '../screens/live_tracking_screen.dart';
import '../screens/messages_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/onboarding_role_select_screen.dart';
import '../screens/operator_dashboard_screen.dart';
import '../screens/location_sharing_screen.dart';
import '../screens/company_selection_screen.dart';
import '../screens/profile_settings_screen.dart';
import '../screens/rate_trip_screen.dart';
import '../screens/rider_home_screen.dart';
import '../screens/route_fare_details_screen.dart';
import '../services/activity_service.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/contacts_service.dart';
import '../services/destination_service.dart';
import '../services/directions_service.dart';
import '../services/live_tracking_service.dart';
import '../services/notifications_service.dart';
import '../services/operator_sharing_service.dart';
import '../services/places_service.dart';
import '../services/company_service.dart';

class AppRoutes {
  static const onboarding = 'onboarding';
  static const auth = 'auth';
  static const home = 'home';
  static const search = 'search';
  static const routeDetails = 'route-details';
  static const track = 'track';
  static const liveTracking = 'live-tracking';
  static const messages = 'messages';
  static const chatThread = 'chat-thread';
  static const activity = 'activity';
  static const rateTrip = 'rate-trip';
  static const notifications = 'notifications';
  static const profile = 'profile';
  static const licenseEntry = 'license-entry';
  static const operatorDashboard = 'operator-dashboard';
  static const companySelection = 'company-selection';
  static const locationSharing = 'location-sharing';

  final GoRouter goRouter;

  AppRoutes({
    required AuthService authService,
    required DirectionsService directionsService,
    required PlacesService placesService,
    required LiveTrackingService trackingService,
    required OperatorSharingService operatorSharing,
    required ChatService chatService,
    required ActivityService activityService,
    required NotificationsService notificationsService,
    required CompanyService companyService,
    required ContactsService contactsService,
    required DestinationService destinationService,
  }) : goRouter = GoRouter(
         initialLocation: '/',
         debugLogDiagnostics: false,
         refreshListenable: authService,
         redirect: (_, state) {
           final isAuthPage =
               state.matchedLocation == '/' || state.matchedLocation == '/auth';
           if (authService.status == AuthStatus.loading) return null;
           if (!authService.isSignedIn && !isAuthPage) return '/';
           if (authService.isSignedIn && isAuthPage) {
             if (authService.isTransport) {
               return authService.hasCompany ? '/home' : '/company-selection';
             }
             return '/home';
           }
           if (authService.isTransport) {
             if (!authService.hasCompany &&
                 state.matchedLocation != '/company-selection') {
               return '/company-selection';
             }
             if (authService.hasCompany &&
                 state.matchedLocation == '/company-selection') {
               return '/home';
             }
             if (const {
               '/messages',
               '/chat-thread',
               '/track',
               '/live-tracking',
               '/location-sharing',
             }.contains(state.matchedLocation)) {
               return '/home';
             }
             if (authService.hasCompany &&
                 (authService.transportBusId ?? '').isEmpty &&
                 state.matchedLocation != '/bus-selection' &&
                 state.matchedLocation != '/profile') {
               return '/bus-selection';
             }
           }
           return null;
         },
         routes: [
           GoRoute(
             path: '/',
             name: onboarding,
             builder: (_, _) =>
                 OnboardingRoleSelectScreen(authService: authService),
           ),
           GoRoute(
             path: '/auth',
             name: auth,
             builder: (_, _) => AuthScreen(authService: authService),
           ),
           GoRoute(
             path: '/home',
             name: home,
             builder: (_, _) => RiderHomeScreen(
               operatorSharing: operatorSharing,
               placesService: placesService,
               trackingService: trackingService,
               companyService: companyService,
               destinationService: destinationService,
               contactsService: contactsService,
               chatService: chatService,
               authService: authService,
             ),
           ),
           GoRoute(
             path: '/search',
             name: search,
             builder: (_, _) => DestinationSearchScreen(
               placesService: placesService,
               destinationService: destinationService,
             ),
           ),
           GoRoute(
             path: '/route-details',
             name: routeDetails,
             builder: (_, _) => RouteFareDetailsScreen(
               directionsService: directionsService,
               destinationService: destinationService,
               trackingService: trackingService,
             ),
           ),
           GoRoute(
             path: '/track',
             name: track,
             redirect: (_, _) =>
                 authService.currentUserRole == 'transport' ? '/home' : null,
             builder: (_, _) =>
                 LiveTrackingScreen(
                  trackingService: trackingService,
                  directionsService: directionsService,
                  destinationService: destinationService,
                ),
           ),
           GoRoute(
             path: '/live-tracking',
             name: liveTracking,
             redirect: (_, _) =>
                 authService.currentUserRole == 'transport' ? '/home' : null,
             builder: (_, _) =>
                 LiveTrackingScreen(
                  trackingService: trackingService,
                  directionsService: directionsService,
                  destinationService: destinationService,
                ),
           ),
           GoRoute(
             path: '/messages',
             name: messages,
             redirect: (_, _) => authService.isTransport ? '/home' : null,
             builder: (_, _) =>
                 MessagesScreen(chatService: chatService, showTrack: true),
           ),
           GoRoute(
             path: '/chat-thread',
             name: chatThread,
             redirect: (_, state) =>
                 state.uri.queryParameters['threadId']?.isNotEmpty == true
                 ? (authService.isTransport ? '/home' : null)
                 : '/messages',
             builder: (_, state) => ChatThreadScreen(
               chatService: chatService,
               threadId: state.uri.queryParameters['threadId']!,
               title: state.uri.queryParameters['title'] ?? 'Conversation',
               peerPhotoUrl: state.uri.queryParameters['peerPhotoUrl'],
             ),
           ),
           GoRoute(
             path: '/activity',
             name: activity,
             builder: (_, _) => ActivityHistoryScreen(
               activityService: activityService,
               showTrack: !authService.isTransport,
               showMessages: !authService.isTransport,
             ),
           ),
           GoRoute(
             path: '/rate-trip',
             name: rateTrip,
             builder: (_, _) =>
                 RateTripScreen(activityService: activityService),
           ),
           GoRoute(
             path: '/notifications',
             name: notifications,
             builder: (_, _) => NotificationsScreen(
               notificationsService: notificationsService,
             ),
           ),
           GoRoute(
             path: '/profile',
             name: profile,
             builder: (_, _) => ProfileSettingsScreen(
               operatorSharing: operatorSharing,
               authService: authService,
               trackingService: trackingService,
             ),
           ),
           GoRoute(
             path: '/license-entry',
             name: licenseEntry,
             builder: (_, _) => const LicenseEntryScreen(),
           ),
           GoRoute(
             path: '/operator-dashboard',
             name: operatorDashboard,
             builder: (_, _) => OperatorDashboardScreen(
               trackingService: trackingService,
               companyService: companyService,
               authService: authService,
             ),
           ),
           GoRoute(
             path: '/company-selection',
             name: companySelection,
             builder: (_, _) => CompanySelectionScreen(
               authService: authService,
               companyService: companyService,
             ),
           ),
           GoRoute(
             path: '/location-sharing',
             name: locationSharing,
             builder: (_, _) => LocationSharingScreen(
               authService: authService,
               trackingService: trackingService,
               contactsService: contactsService,
             ),
           ),
           GoRoute(
             path: '/bus-selection',
             name: 'bus-selection',
             builder: (_, _) => BusSelectionScreen(
               operatorSharing: operatorSharing,
               authService: authService,
               companyService: companyService,
             ),
           ),
         ],
       );
}
