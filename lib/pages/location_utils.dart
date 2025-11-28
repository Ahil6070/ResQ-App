import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:latlong2/latlong.dart';

Future<String> getAddressFromLatLng(double lat, double lng) async {
  const apiKey = 'hecifTUy3MD6SKqx5gT0';
  final url = 'https://api.maptiler.com/geocoding/$lng,$lat.json?key=$apiKey';

  try {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['features'] != null && data['features'].isNotEmpty) {
        return data['features'][0]['place_name'];
      }
    }
    return 'Unknown Location';
  } catch (e) {
    print('Error fetching address: $e');
    return 'Error fetching location';
  }
}

Future<List<LatLng>> getRouteCoordinates(LatLng start, LatLng end) async {
  final url = 'http://router.project-osrm.org/route/v1/driving/'
      '${start.longitude},${start.latitude};'
      '${end.longitude},${end.latitude}'
      '?overview=full&geometries=geojson';

  try {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['routes'] != null && data['routes'].isNotEmpty) {
        final coordinates = data['routes'][0]['geometry']['coordinates'] as List;
        return coordinates
            .map((coord) => LatLng(coord[1].toDouble(), coord[0].toDouble()))
            .toList();
      }
    }
    return [];
  } catch (e) {
    print('Error fetching route: $e');
    return [];
  }
}