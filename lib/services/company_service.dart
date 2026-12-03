import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

class TransportBus {
  final String id;
  final String? companyId;
  final String? companyName;
  final String name;
  final String route;
  final String routeId;
  final List<String> stops;
  final String? operatingHours;
  final String? serviceType;

  const TransportBus({
    required this.id,
    this.companyId,
    this.companyName,
    required this.name,
    required this.route,
    required this.routeId,
    required this.stops,
    this.operatingHours,
    this.serviceType,
  });

  List<String> get routeStopNames => route
      .split('⇄')
      .map((stop) => stop.trim())
      .where((stop) => stop.isNotEmpty)
      .toList(growable: false);
}

class CompanyService {
  final FirebaseFirestore _firestore;

  CompanyService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<TransportCompany>> watchCompanies() {
    return Stream<List<TransportCompany>>.multi((controller) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? busSubscription;
      final companySubscription = _firestore
          .collection('companies')
          .snapshots()
          .listen((snapshot) async {
            if (snapshot.docs.isNotEmpty) {
              await busSubscription?.cancel();
              busSubscription = null;
              final companies = snapshot.docs
                  .map(
                    (doc) => TransportCompany(
                      id: doc.id,
                      name: (doc.data()['name'] as String?) ?? doc.id,
                      logoUrl: doc.data()['logoUrl'] as String?,
                    ),
                  )
                  .toList();
              companies.sort(
                (first, second) => first.name.compareTo(second.name),
              );
              controller.add(companies);
              return;
            }

            busSubscription ??= _firestore
                .collection('buses')
                .snapshots()
                .listen(
                  (busSnapshot) =>
                      controller.add(_companiesFromBuses(busSnapshot.docs)),
                  onError: controller.addError,
                );
          }, onError: controller.addError);
      controller.onCancel = () async {
        await companySubscription.cancel();
        await busSubscription?.cancel();
      };
    });
  }

  List<TransportCompany> _companiesFromBuses(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> buses,
  ) {
    final companiesById = <String, TransportCompany>{};
    for (final bus in buses) {
      final data = bus.data();
      final companyId = _companyId(data);
      final companyName = _companyName(data);
      if (companyId == null ||
          companyId.isEmpty ||
          companyName == null ||
          companyName.isEmpty) {
        continue;
      }
      companiesById.putIfAbsent(
        companyId,
        () => TransportCompany(id: companyId, name: companyName),
      );
    }
    final companies = companiesById.values.toList();
    companies.sort((first, second) => first.name.compareTo(second.name));
    return companies;
  }

  String? _companyId(Map<String, dynamic> data) =>
      (data['companyId'] as String?) ?? (data['id'] as String?);

  String? _companyName(Map<String, dynamic> data) =>
      (data['companyName'] as String?) ?? (data['name'] as String?);

  Stream<List<BusRoute>> watchCompanyRoutes(String companyId) {
    return _firestore
        .collection('routes')
        .where('companyId', isEqualTo: companyId)
        .snapshots()
        .map((snapshot) => _parseRoutes(snapshot.docs));
  }

  Future<List<BusRoute>> getAllRoutes() async {
    final snapshot = await _firestore.collection('routes').get();
    return _parseRoutes(snapshot.docs);
  }

  Future<List<BusRoute>> getCompanyRoutes(String companyId) async {
    final snapshot = await _firestore
        .collection('routes')
        .where('companyId', isEqualTo: companyId)
        .get();
    return _parseRoutes(snapshot.docs);
  }

  List<BusRoute> _parseRoutes(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    final routes = <BusRoute>[];
    for (final document in documents) {
      final data = document.data();
      final companyId = data['companyId'] as String?;
      if (companyId == null) continue;

      final stops = <Stop>[];
      final coordinates = data['stopCoordinates'];
      if (coordinates is List) {
        for (final coordinate in coordinates.whereType<Map>()) {
          try {
            stops.add(Stop.fromMap(Map<Object?, Object?>.from(coordinate)));
          } on FormatException {
            continue;
          }
        }
      }
      if (stops.length < 2) continue;

      routes.add(
        BusRoute(
          id: document.id,
          companyId: companyId,
          name: (data['name'] as String?) ?? document.id,
          stops: stops,
        ),
      );
    }
    return routes;
  }

  Stream<List<TransportBus>> watchBuses() {
    return _firestore.collection('buses').snapshots().map((snapshot) {
      final buses = snapshot.docs.map((doc) {
        final data = doc.data();
        final stops = data['stops'] ?? data['stopKeys'];
        return TransportBus(
          id: doc.id,
          companyId: _companyId(data),
          companyName: _companyName(data),
          name: (data['name'] as String?) ?? doc.id,
          route: (data['route'] as String?) ?? 'Route unavailable',
          routeId: (data['routeId'] as String?) ?? '',
          stops: (stops is List ? stops : const <dynamic>[])
              .whereType<String>()
              .toList(),
          operatingHours: data['operatingHours'] as String?,
          serviceType: data['serviceType'] as String?,
        );
      }).toList();
      buses.sort((first, second) => first.name.compareTo(second.name));
      return buses;
    });
  }
}
