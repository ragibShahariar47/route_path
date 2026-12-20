import 'package:flutter/foundation.dart';
// ignore: depend_on_referenced_packages
import 'package:latlong2/latlong.dart';

import '../models/models.dart';
import '../utils/geo_utils.dart';
import 'company_service.dart';
import 'stop_catalog.dart';

class DestinationService extends ChangeNotifier {
  final CompanyService companyService;

  String? destinationName;
  LatLng? destinationLocation;
  Set<String> servingRouteIds = {};
  Set<String> servingCompanyIds = {};

  final StopCatalog _catalog;

  DestinationService(this.companyService, {StopCatalog? catalog})
    : _catalog = catalog ?? StopCatalog.shared;

  bool get hasDestination => destinationName != null;

  Future<void> setDestination(String name, LatLng? location) async {
    final routes = (await _catalog.routes()).map((r) => r.toBusRoute());
    final normalizedName = name.trim().toLowerCase();
    final routeIds = <String>{};
    final companyIds = <String>{};

    for (final route in routes) {
      final servesDestination = route.stops.any(
        (stop) =>
            stop.name.trim().toLowerCase() == normalizedName ||
            (location != null && isWithinRadius(stop.location, location, 150)),
      );
      if (servesDestination) {
        routeIds.add(route.id);
        companyIds.add(route.companyId);
      }
    }

    destinationName = name;
    destinationLocation = location;
    servingRouteIds = routeIds;
    servingCompanyIds = companyIds;
    notifyListeners();
  }

  void clear() {
    destinationName = null;
    destinationLocation = null;
    servingRouteIds = {};
    servingCompanyIds = {};
    notifyListeners();
  }

  bool busMatches(LiveBus bus) {
    if (!hasDestination) return true;
    if (bus.routeId.isNotEmpty) {
      return servingRouteIds.contains(bus.routeId);
    }
    return servingCompanyIds.contains(bus.companyId);
  }
}
