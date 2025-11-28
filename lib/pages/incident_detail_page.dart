import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geocoding/geocoding.dart';
class IncidentDetailPage extends StatefulWidget {
  final Map<String, dynamic> incident;
  final Function(int, bool) onStatusChanged;
  final Position? currentPosition;

  const IncidentDetailPage({
    Key? key,
    required this.incident,
    required this.onStatusChanged,
    this.currentPosition,  // Add this parameter
  }) : super(key: key);

  @override
  _IncidentDetailPageState createState() => _IncidentDetailPageState();
}

class _IncidentDetailPageState extends State<IncidentDetailPage> {
  late bool _currentStatus;
  final supabase = Supabase.instance.client;
  bool _isUpdating = false;
  late Future<Position> _currentPosition;
  late MapController _mapController;
  LatLng? _incidentLocation;
  List<LatLng> _routeCoordinates = [];
  bool _showRoute = false;
  bool _isLoadingRoute = false;
  bool _showLegend = true;
  double _routeDistance = 0.0;
  double _estimatedTime = 0.0;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.incident['STATUS'] == true;
    _mapController = MapController();
    _currentPosition = _determinePosition();
    _extractIncidentLocation();
  }

 void _extractIncidentLocation() async {
  try {
    // 1. Fetch the LatLng string from IncidentReport table
    final response = await supabase
      .from('IncidentReport')
      .select('LatLng')
      .eq('id', widget.incident['id'])
      .single();

    final latLngString = response['LatLng']?.toString();

    // 2. Parse the "LatLng(lat, lng)" format
    if (latLngString != null) {
      final regExp = RegExp(r'LatLng\(([^,]+),\s*([^)]+)\)');
      final match = regExp.firstMatch(latLngString);
      
      if (match != null && match.groupCount == 2) {
        _incidentLocation = LatLng(
          double.parse(match.group(1)!.trim()),
          double.parse(match.group(2)!.trim()),
        );
        return;
      }
    }

    // 3. Fallback to default location if parsing fails
    _incidentLocation = LatLng(10.0505, 76.3300);
    debugPrint('Using default location for incident ${widget.incident['id']}');
    
  } catch (e) {
    _incidentLocation = LatLng(10.0505, 76.3300);
    debugPrint('Error fetching/parsing LatLng: $e');
  }

  // Update UI if needed
  if (mounted) {
    setState(() {});
  }
}

  Future<Position> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }

    return await Geolocator.getCurrentPosition();
  }

  Future<List<LatLng>> getOSRMRoute(LatLng start, LatLng end) async {
    try {
      final String url = 
        'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson';
      
      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['code'] == 'Ok' && data['routes'] != null && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final geometry = route['geometry'];
          
          // Calculate distance and time
          if (route['distance'] != null) {
            _routeDistance = (route['distance'] as num).toDouble() / 1000; // Convert to km
          }
          if (route['duration'] != null) {
            _estimatedTime = (route['duration'] as num).toDouble() / 60; // Convert to minutes
          }
          
          if (geometry != null && geometry['coordinates'] != null) {
            final List<dynamic> points = geometry['coordinates'];
            return points.map((point) => LatLng(point[1], point[0])).toList();
          }
        }
      }
      throw Exception('Failed to fetch route from OSRM');
    } catch (e) {
      throw Exception('Error fetching route: $e');
    }
  }

  void _calculateAndShowRoute() async {
    if (_incidentLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Incident location not available')),
      );
      return;
    }

    setState(() {
      _isLoadingRoute = true;
      _routeDistance = 0.0;
      _estimatedTime = 0.0;
    });

    try {
      final position = await Geolocator.getCurrentPosition();
      final start = LatLng(position.latitude, position.longitude);
      
      final route = await getOSRMRoute(start, _incidentLocation!);
      
      setState(() {
        _routeCoordinates = route;
        _showRoute = true;
        
        final centerLat = (start.latitude + _incidentLocation!.latitude) / 2;
        final centerLng = (start.longitude + _incidentLocation!.longitude) / 2;
        
        final latDifference = (start.latitude - _incidentLocation!.latitude).abs();
        final lngDifference = (start.longitude - _incidentLocation!.longitude).abs();
        final maxDifference = latDifference > lngDifference ? latDifference : lngDifference;
        final zoomLevel = maxDifference > 0.05 ? 11.0 : 12.0;
        
        _mapController.move(LatLng(centerLat, centerLng), zoomLevel);
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to calculate route. Please try again.')),
      );
    } finally {
      setState(() {
        _isLoadingRoute = false;
      });
    }
  }

  void _clearRoute() {
    setState(() {
      _showRoute = false;
      _routeCoordinates = [];
      _routeDistance = 0.0;
      _estimatedTime = 0.0;
    });
  }

  Future<void> _updateStatus(bool newStatus) async {
    if (_isUpdating) return;
    
    setState(() {
      _isUpdating = true;
    });

    try {
      await supabase
          .from('IncidentReport')
          .update({'STATUS': newStatus})
          .eq('id', widget.incident['id']);

      setState(() {
        _currentStatus = newStatus;
      });

      widget.onStatusChanged(widget.incident['id'], newStatus);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Status updated successfully!")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to update status")),
      );
    } finally {
      setState(() {
        _isUpdating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Scaffold(
      appBar: AppBar(
        title: Text("Incident Details", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
        ),
        actions: [
          IconButton(
            icon: _isUpdating 
                ? SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : Icon(Icons.edit_note, size: 28),
            onPressed: _isUpdating 
                ? null 
                : () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text("Change Status", style: TextStyle(fontWeight: FontWeight.bold)),
                        content: Text(
                            "Are you sure you want to mark this incident as ${_currentStatus ? 'Pending' : 'Resolved'}?"),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text("Cancel", style: TextStyle(color: colorScheme.onSurface)),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _updateStatus(!_currentStatus);
                            },
                            child: Text("Confirm", style: TextStyle(color: colorScheme.primary)),
                          ),
                        ],
                      ),
                    );
                  },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Incident Summary Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              shadowColor: colorScheme.shadow.withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 4,
                          height: 60,
                          decoration: BoxDecoration(
                            color: _currentStatus ? Colors.green : Colors.orange,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.incident['description'] ?? "No Description",
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(Icons.location_on, color: Colors.red, size: 20),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      widget.incident['Location'] ?? "No Location",
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: theme.colorScheme.onSurface.withOpacity(0.8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Status",
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.6),
                              ),
                            ),
                            SizedBox(height: 4),
                            GestureDetector(
                              onTap: () {
                                _updateStatus(!_currentStatus);
                              },
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _currentStatus 
                                      ? Colors.green.withOpacity(0.1)
                                      : Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _currentStatus ? Icons.check_circle : Icons.pending,
                                      color: _currentStatus ? Colors.green : Colors.orange,
                                      size: 16,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      _currentStatus ? "Resolved" : "Pending",
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: _currentStatus ? Colors.green : Colors.orange,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              "Reported",
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.6),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              widget.incident['created_at'] ?? "Unknown",
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),
            
            // Map Section
            Text(
              "Incident Location",
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                height: 300,
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: FutureBuilder<Position>(
                        future: _currentPosition,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.primary,
                              ),
                            );
                          } else if (snapshot.hasError) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.location_off, size: 40, color: Colors.grey),
                                  SizedBox(height: 8),
                                  Text(
                                    "Location unavailable",
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            );
                          } else if (!snapshot.hasData) {
                            return Center(child: Text("Unable to get location"));
                          }

                          final position = snapshot.data!;
                          final mapCenter = _incidentLocation ?? 
                                           LatLng(position.latitude, position.longitude);
                          
                          return FlutterMap(
                            options: MapOptions(
                              initialCenter: mapCenter,
                              initialZoom: 13.0,
                              onTap: (_, point) {
                                setState(() {
                                  _showLegend = !_showLegend;
                                });
                              },
                            ),
                            mapController: _mapController,
                            children: [
                              TileLayer(
                                urlTemplate: "https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=hecifTUy3MD6SKqx5gT0",
                                userAgentPackageName: 'com.example.app',
                              ),
                              MarkerLayer(
                                markers: [
                                  // User's current location
                                  Marker(
                                    width: 60.0,
                                    height: 60.0,
                                    point: LatLng(position.latitude, position.longitude),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: colorScheme.primary.withOpacity(0.2),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colorScheme.primary,
                                          width: 2,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.person_pin_circle,
                                        color: colorScheme.primary,
                                        size: 30,
                                      ),
                                    ),
                                  ),
                                  // Incident location marker
                                  if (_incidentLocation != null)
                                    Marker(
                                      width: 60.0,
                                      height: 60.0,
                                      point: _incidentLocation!,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(0.2),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.red,
                                            width: 2,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.warning_rounded,
                                          color: Colors.red,
                                          size: 30,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (_showRoute && _routeCoordinates.isNotEmpty)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: _routeCoordinates,
                                      color: colorScheme.primary.withOpacity(0.7),
                                      strokeWidth: 4.0,
                                    ),
                                  ],
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Column(
                        children: [
                          FloatingActionButton.small(
                            heroTag: 'location',
                            onPressed: () async {
                              final position = await Geolocator.getCurrentPosition();
                              _mapController.move(
                                LatLng(position.latitude, position.longitude),
                                15.0,
                              );
                            },
                            child: Icon(Icons.my_location, size: 20),
                            backgroundColor: colorScheme.surface,
                            foregroundColor: colorScheme.primary,
                            elevation: 2,
                          ),
                          SizedBox(height: 8),
                          if (_incidentLocation != null)
                            FloatingActionButton.small(
                              heroTag: 'route',
                              onPressed: _showRoute ? _clearRoute : _calculateAndShowRoute,
                              child: Icon(
                                _showRoute ? Icons.close : Icons.directions,
                                size: 20,
                              ),
                              backgroundColor: _showRoute 
                                  ? Colors.red.withOpacity(0.9)
                                  : Colors.green.withOpacity(0.9),
                              foregroundColor: Colors.white,
                              elevation: 2,
                            ),
                          SizedBox(height: 8),
                          FloatingActionButton.small(
                            heroTag: 'legend',
                            onPressed: () {
                              setState(() {
                                _showLegend = !_showLegend;
                              });
                            },
                            child: Icon(
                              _showLegend ? Icons.legend_toggle : Icons.legend_toggle_outlined,
                              size: 20,
                            ),
                            backgroundColor: colorScheme.surface,
                            foregroundColor: colorScheme.primary,
                            elevation: 2,
                          ),
                        ],
                      ),
                    ),
                    // Map Legend
                    if (_showLegend)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        child: Material(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          elevation: 2,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Legend",
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 8),
                                _buildLegendItem(
                                  icon: Icons.person_pin_circle,
                                  color: colorScheme.primary,
                                  label: "Your Location",
                                ),
                                SizedBox(height: 4),
                                _buildLegendItem(
                                  icon: Icons.warning_rounded,
                                  color: Colors.red,
                                  label: "Incident",
                                ),
                                if (_showRoute && _routeCoordinates.isNotEmpty)
                                  SizedBox(height: 4),
                                if (_showRoute && _routeCoordinates.isNotEmpty)
                                  _buildLegendItem(
                                    icon: Icons.alt_route,
                                    color: colorScheme.primary,
                                    label: "Route",
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_isLoadingRoute)
                      Center(
                        child: Material(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          elevation: 4,
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colorScheme.primary,
                                  ),
                                ),
                                SizedBox(height: 12),
                                Text(
                                  "Calculating route...",
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            
            // Image Section
            if (widget.incident['image_url'] != null) ...[
              SizedBox(height: 20),
              Text(
                "Incident Photo",
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Container(
                      height: 200,
                      width: double.infinity,
                      child: Image.network(
                        widget.incident['image_url'],
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.broken_image, size: 40, color: Colors.grey),
                                SizedBox(height: 8),
                                Text("Failed to load image"),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.7),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            // Route Information
            if (_showRoute && _routeCoordinates.isNotEmpty) ...[
              SizedBox(height: 20),
              Text(
                "Route Details",
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildRouteDetail(
                            icon: Icons.alt_route,
                            value: "${_routeDistance.toStringAsFixed(1)} km",
                            label: "Distance",
                          ),
                          _buildRouteDetail(
                            icon: Icons.timer,
                            value: "${_estimatedTime.toStringAsFixed(0)} min",
                            label: "Estimated Time",
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text(
                        "Directions are approximate. Please drive safely and follow traffic rules.",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.6),
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem({
    required IconData icon,
    required Color color,
    required String label,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        SizedBox(width: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildRouteDetail({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Column(
      children: [
        Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary),
        SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
      ],
    );
  }
}