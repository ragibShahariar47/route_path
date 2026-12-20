import 'dart:math' as math;

/// Government bus fare rules for Dhaka city.
///
/// Source: Road Transport and Highways Division notification of
/// 22 September 2026 (city bus Tk 2.70/km, minibus Tk 2.60/km, minimum fare
/// Tk 10 for buses and Tk 8 for minibuses). If the government changes the
/// rates again, change only the numbers in this class.
class FareRates {
  FareRates._();

  static const double busPerKm = 2.70;
  static const double minibusPerKm = 2.60;
  static const int busMinimum = 10;
  static const int minibusMinimum = 8;
  static const String effectiveFrom = '22 September 2026';
}

/// Estimated fare in Taka for [meters] travelled along the route.
///
/// Rounded to the nearest Taka and never below the minimum fare.
int estimateFareTaka(double meters, {bool minibus = false}) {
  final perKm = minibus ? FareRates.minibusPerKm : FareRates.busPerKm;
  final minimum = minibus ? FareRates.minibusMinimum : FareRates.busMinimum;
  final fare = (math.max(meters, 0) / 1000 * perKm).round();
  return math.max(minimum, fare);
}
