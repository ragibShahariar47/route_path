import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_path/models/models.dart';
import 'package:route_path/utils/geo_utils.dart';

const _metersPerLatitudeDegree = 111195.0;

Stop _stop(String id, double latitude, double longitude) => Stop(
  id: id,
  name: id,
  location: LatLng(latitude, longitude),
  routeCount: 1,
  walkMinutes: 0,
);

BusRoute _route(String id, List<LatLng> points) => BusRoute(
  id: id,
  companyId: 'company',
  name: id,
  stops: [
    for (var index = 0; index < points.length; index++)
      _stop('$id-$index', points[index].latitude, points[index].longitude),
  ],
);

void main() {
  group('distanceToPolylineMeters', () {
    test('returns approximately zero for a point on a segment', () {
      final distance = distanceToPolylineMeters(const LatLng(0, 0.005), const [
        LatLng(0, 0),
        LatLng(0, 0.01),
      ]);

      expect(distance, closeTo(0, 0.1));
    });

    test('returns approximately 100 metres for a point off a segment', () {
      final distance = distanceToPolylineMeters(
        LatLng(100 / _metersPerLatitudeDegree, 0.005),
        const [LatLng(0, 0), LatLng(0, 0.01)],
      );

      expect(distance, closeTo(100, 1));
    });
  });

  test('measures progress along a two-segment line', () {
    const first = LatLng(0, 0);
    const corner = LatLng(0, 0.01);
    const end = LatLng(0.01, 0.01);
    final point = LatLng(0.005, 0.01);
    final distance = const Distance();
    final expected =
        distance.as(LengthUnit.Meter, first, corner) +
        distance.as(LengthUnit.Meter, corner, point);

    expect(
      progressAlongPolylineMeters(point, const [first, corner, end]),
      closeTo(expected, 1),
    );
  });

  group('nearestRoute', () {
    test('returns null when the route is 200 metres away', () {
      final route = _route('far', const [LatLng(0, 0), LatLng(0, 0.01)]);
      final point = LatLng(200 / _metersPerLatitudeDegree, 0.005);

      expect(nearestRoute(point, [route]), isNull);
    });

    test('returns the closer of two routes', () {
      final fartherRoute = _route('farther', [
        LatLng(100 / _metersPerLatitudeDegree, 0),
        LatLng(100 / _metersPerLatitudeDegree, 0.01),
      ]);
      final closerRoute = _route('closer', [
        LatLng(20 / _metersPerLatitudeDegree, 0),
        LatLng(20 / _metersPerLatitudeDegree, 0.01),
      ]);
      final point = const LatLng(0, 0.005);

      expect(
        nearestRoute(point, [fartherRoute, closerRoute])?.route,
        closerRoute,
      );
    });
  });
}
