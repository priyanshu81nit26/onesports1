import 'package:latlong2/latlong.dart';

class AppConstants {
  const AppConstants._();

  static const String appName = 'OneSports';
  static const String appTagline = 'Find local games. Fill local grounds.';
  static const String tileUserAgent = 'com.onesports.app';
  static const String darkTileUrl =
      'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png';

  static const List<String> tileSubdomains = <String>['a', 'b', 'c', 'd'];
  static const LatLng defaultMapCenter = LatLng(20.5937, 78.9629);
  static const double defaultMapZoom = 5.0;
  static const double cityRadiusKm = 25.0;
}
