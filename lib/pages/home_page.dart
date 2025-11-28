import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:test_run/pages/location_utils.dart' as location_utils;
import 'user_profile_page.dart';
import 'incident_form_page.dart';
import 'authority_home_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomePage extends StatefulWidget {
  final bool showAuthorityDialog;
  
  const HomePage({Key? key, this.showAuthorityDialog = false}) : super(key: key);
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _dialogShown = false; 
  bool _showRecentIncidents = false;
  late Future<Position> _currentPosition;
  final SupabaseClient supabase = Supabase.instance.client;
  late MapController _mapController;
  bool _isLoading = false;
  String? _userRole;
  List<LatLng> _routeCoordinates = [];
  bool _showLoading = true;
  List<Map<String, dynamic>> _incidents = [];
  bool _fetchingIncidents = false;
  
  // Static locations
  final LatLng _policeStationLocation = LatLng(10.057041781646848, 76.28758695306944);
  final LatLng _hospitalLocation = LatLng(10.033325473828864, 76.29364400703895);
  final LatLng _fireStationLocation = LatLng(10.019940748111502, 76.33416650534446);
  
  LatLng? _selectedDestination;
  bool _showRoute = false;
  bool _showLegend = true;
  final TextEditingController _suggestionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    debugPrint("HomePage init - showAuthorityDialog: ${widget.showAuthorityDialog}");
    Future.delayed(Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _showLoading = false);
      }
    });
     WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.showAuthorityDialog) {
        _showAuthoritySelectionDialog(context, true);
      }
    });
    _mapController = MapController();
    _currentPosition = _determinePosition();
    _fetchUserRole();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _showDialogIfNeeded();
  }

  @override
  void dispose() {
    _suggestionController.dispose();
    super.dispose();
  }

  void _showDialogIfNeeded() {
    if (widget.showAuthorityDialog && !_dialogShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        debugPrint("Showing authority dialog");
        _dialogShown = true;
        _showAuthoritySelectionDialog(context, true);
      });
    }
  }

  Future<void> _fetchUserRole() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw Exception("User not logged in");
      }

      final response = await supabase
          .from('userData')
          .select('role')
          .eq('uid', user.id)
          .single();

      setState(() {
        _userRole = response['role'];
      });

      print(_userRole);
      if (_userRole == "Police" || _userRole == "Hospital") {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => AuthorityHomePage(),
          ),
        );
      }
    } catch (e) {
      print("Error fetching role: $e");
    }
  }

  Future<Position> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print("Location services are disabled.");
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        print("Location permissions are denied.");
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      print("Location permissions are permanently denied.");
      return Future.error('Location permissions are permanently denied.');
    }

    try {
      Position position = await Geolocator.getCurrentPosition();
      print("Fetched position: ${position.latitude}, ${position.longitude}");
      return position;
    } catch (e) {
      print("Error fetching position: $e");
      return Future.error('Error fetching position: $e');
    }
  }

  Future<void> _fetchRecentIncidents() async {
    if (_fetchingIncidents) return;
    
    setState(() {
      _fetchingIncidents = true;
    });

    try {
      final response = await supabase
          .from('IncidentReport')
          .select('*')
          .order('created_at', ascending: false)
          .limit(10);

      if (response != null && response.isNotEmpty) {
        setState(() {
          _incidents = List<Map<String, dynamic>>.from(response);
        });
      } else {
        setState(() {
          _incidents = [];
        });
      }
    } catch (e) {
      print("Error fetching incidents: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to fetch incidents: $e")),
      );
    } finally {
      setState(() {
        _fetchingIncidents = false;
      });
    }
  }

  void _toggleRecentIncidents() async {
    if (!_showRecentIncidents) {
      await _fetchRecentIncidents();
    }
    setState(() {
      _showRecentIncidents = !_showRecentIncidents;
    });
  }

  void _calculateAndShowRoute(LatLng destination) async {
    setState(() {
      _isLoading = true;
      _selectedDestination = destination;
    });

    try {
      final position = await Geolocator.getCurrentPosition();
      final start = LatLng(position.latitude, position.longitude);
      final route = await location_utils.getRouteCoordinates(start, destination);
      
      setState(() {
        _routeCoordinates = route;
        _showRoute = true;
        
        // Calculate a center point between start and destination
        final centerLat = (start.latitude + destination.latitude) / 2;
        final centerLng = (start.longitude + destination.longitude) / 2;
        
        // Determine appropriate zoom level based on distance
        final latDifference = (start.latitude - destination.latitude).abs();
        final lngDifference = (start.longitude - destination.longitude).abs();
        final maxDifference = latDifference > lngDifference ? latDifference : lngDifference;
        final zoomLevel = maxDifference > 0.05 ? 11.0 : 12.0;
        
        // Move to the center point with an appropriate zoom level
        _mapController.move(LatLng(centerLat, centerLng), zoomLevel);
      });
    } catch (e) {
      print('Error calculating route: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to calculate route: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _clearRoute() {
    setState(() {
      _showRoute = false;
      _routeCoordinates = [];
      _selectedDestination = null;
    });
  }

  Future<String> getAddressFromLatLng(double latitude, double longitude) async {
    try {
      return await location_utils.getAddressFromLatLng(latitude, longitude);
    } catch (e) {
      print("Error getting address: $e");
      return "Unknown location";
    }
  }

  void _showSafetyTips() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Safety Tips:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            SizedBox(height: 8),
            Text("• Keep emergency contacts easily accessible"),
            Text("• Stay aware of your surroundings at all times"),
            Text("• Share your location with trusted contacts"),
            Text("• Keep a first aid kit in your home and vehicle"),
            Text("• Learn basic CPR and first aid techniques"),
            Text("• Have emergency evacuation plans for your home"),
          ],
        ),
        duration: Duration(seconds: 10),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        action: SnackBarAction(
          label: "DISMISS",
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }

  void _showSuggestionDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Suggest Improvements"),
          content: TextField(
            controller: _suggestionController,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: "Share your suggestions to improve ResQ...",
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text("CANCEL"),
            ),
            ElevatedButton(
              onPressed: () {
                // Here you would typically save the suggestion to your database
                if (_suggestionController.text.isNotEmpty) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Thank you for your feedback!")),
                  );
                  _suggestionController.clear();
                }
              },
              child: Text("SUBMIT"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_userRole == "Police" || _userRole == "Hospital") {
      return AuthorityHomePage();
    }
    if (_showLoading) {
      return Scaffold(
        backgroundColor: Colors.blue.shade800,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                strokeWidth: 5,
              ),
              SizedBox(height: 20),
              Text(
                "Loading ResQ...",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "ResQ Home",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        backgroundColor: Colors.blue.shade800,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: Icon(Icons.account_circle, color: Colors.white, size: 30),
            onPressed: () {
              final user = supabase.auth.currentUser;
              if (user != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => UserProfilePage(
                      name: user.userMetadata?['name'] ?? 'No Name',
                      email: user.email ?? 'No Email',
                      phone: user.phone ?? 'No Phone',
                    ),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("User not logged in")),
                );
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.blue.shade800, Colors.blue.shade200],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Text(
                  "Welcome to ResQ",
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Container(
                height: 300, // Increased height for better map visibility with legend
                margin: EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 10,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: FutureBuilder<Position>(
                        future: _currentPosition,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Center(child: CircularProgressIndicator());
                          } else if (snapshot.hasError) {
                            return Center(child: Text("Error: ${snapshot.error}"));
                          } else if (!snapshot.hasData) {
                            return Center(child: Text("Unable to get location"));
                          }

                          final position = snapshot.data!;
                          return FlutterMap(
                            options: MapOptions(
                              initialCenter: LatLng(position.latitude, position.longitude),
                              initialZoom: 12.0,
                              onTap: (_, point) {
                                // This would hide the legend when tapping on the map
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
                                    child: Icon(Icons.my_location, color: Colors.blue, size: 30),
                                  ),
                                  // Police station marker
                                  Marker(
                                    width: 60.0,
                                    height: 60.0,
                                    point: _policeStationLocation,
                                    child: GestureDetector(
                                      onTap: () => _calculateAndShowRoute(_policeStationLocation),
                                      child: Icon(Icons.local_police, color: Colors.blue.shade800, size: 30),
                                    ),
                                  ),
                                  // Hospital marker
                                  Marker(
                                    width: 60.0,
                                    height: 60.0,
                                    point: _hospitalLocation,
                                    child: GestureDetector(
                                      onTap: () => _calculateAndShowRoute(_hospitalLocation),
                                      child: Icon(Icons.local_hospital, color: Colors.red, size: 30),
                                    ),
                                  ),
                                  // Fire station marker
                                  Marker(
                                    width: 60.0,
                                    height: 60.0,
                                    point: _fireStationLocation,
                                    child: GestureDetector(
                                      onTap: () => _calculateAndShowRoute(_fireStationLocation),
                                      child: Icon(Icons.fire_truck, color: Colors.orange, size: 30),
                                    ),
                                  ),
                                ],
                              ),
                              if (_showRoute && _routeCoordinates.isNotEmpty)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: _routeCoordinates,
                                      color: Colors.blue.withOpacity(0.7),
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
                      top: 16,
                      right: 16,
                      child: Column(
                        children: [
                          FloatingActionButton(
                            onPressed: () async {
                              final position = await Geolocator.getCurrentPosition();
                              _mapController.move(
                                LatLng(position.latitude, position.longitude),
                                13.0,
                              );
                            },
                            child: Icon(Icons.my_location, color: Colors.white),
                            backgroundColor: Colors.blue.shade800,
                            elevation: 5,
                            mini: true,
                          ),
                          SizedBox(height: 8),
                          if (_showRoute)
                            FloatingActionButton(
                              onPressed: _clearRoute,
                              child: Icon(Icons.clear, color: Colors.white),
                              backgroundColor: Colors.red,
                              elevation: 5,
                              mini: true,
                            ),
                          SizedBox(height: 8),
                          FloatingActionButton(
                            onPressed: () {
                              setState(() {
                                _showLegend = !_showLegend;
                              });
                            },
                            child: Icon(
                              _showLegend ? Icons.visibility_off : Icons.visibility,
                              color: Colors.white,
                            ),
                            backgroundColor: Colors.blue.shade800,
                            elevation: 5,
                            mini: true,
                          ),
                        ],
                      ),
                    ),
                    // Map Legend
                    if (_showLegend)
                      Positioned(
                        bottom: 16,
                        left: 16,
                        child: Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.8),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Legend",
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.my_location, color: Colors.blue, size: 20),
                                  SizedBox(width: 4),
                                  Text("Your Location"),
                                ],
                              ),
                              Row(
                                children: [
                                  Icon(Icons.local_police, color: Colors.blue.shade800, size: 20),
                                  SizedBox(width: 4),
                                  Text("Police Station"),
                                ],
                              ),
                              Row(
                                children: [
                                  Icon(Icons.local_hospital, color: Colors.red, size: 20),
                                  SizedBox(width: 4),
                                  Text("Hospital"),
                                ],
                              ),
                              Row(
                                children: [
                                  Icon(Icons.fire_truck, color: Colors.orange, size: 20),
                                  SizedBox(width: 4),
                                  Text("Fire Station"),
                                ],
                              ),
                              Text("Tap on marker for directions", style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                            ],
                          ),
                        ),
                      ),
                    if (_isLoading)
                      Center(
                        child: Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 16),
                              Text("Calculating route..."),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: 32),
              _buildQuickAccessButton(context, "Report Emergency Incident", Icons.warning, true),
              SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ElevatedButton(
                  onPressed: _toggleRecentIncidents,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 5,
                    shadowColor: Colors.black.withOpacity(0.2),
                  ),
                  child: _fetchingIncidents
                      ? CircularProgressIndicator()
                      : Text(
                          _showRecentIncidents ? "Hide Recent Incidents" : "Show Recent Incidents",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade800,
                          ),
                        ),
                ),
              ),
              SizedBox(height: 32),
              if (_showRecentIncidents) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    "Recent Incidents",
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Container(
                  height: 200,
                  margin: EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: _incidents.isEmpty
                      ? Center(
                          child: Text(
                            _fetchingIncidents ? "Loading incidents..." : "No incidents found",
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.all(16),
                          itemCount: _incidents.length,
                          itemBuilder: (context, index) {
                            final incident = _incidents[index];
                            return Card(
                              margin: EdgeInsets.only(bottom: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 3,
                              child: ListTile(
                                leading: _getIncidentIcon(incident['authority']),
                                title: Text(
                                  incident['description'] ?? 'No description available',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (incident['incident_type'] != null)
                                      Text(
                                        "Type: ${incident['incident_type']}",
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    SizedBox(height: 4),
                                    Text(
                                      "Reported on: ${_formatDate(incident['created_at'])}",
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () {},
                              ),
                            );
                          },
                        ),
                ),
                SizedBox(height: 32),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  "Help & Resources",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              if (_userRole == "Police" || _userRole == "Hospital") ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => AuthorityHomePage()),
                      );
                    },
                    icon: Icon(Icons.admin_panel_settings, color: Colors.white),
                    label: Text(
                      "Go to Authority Page",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade800,
                      padding: EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 5,
                      shadowColor: Colors.black.withOpacity(0.2),
                    ),
                  ),
                ),
                SizedBox(height: 16),
              ],
              SizedBox(height: 16),
              _buildHelpResourceButton(context, "Safety Tips", Icons.security, _showSafetyTips),
              SizedBox(height: 16),
              _buildHelpResourceButton(context, "Suggest Improvements", Icons.lightbulb, _showSuggestionDialog),
              SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _getIncidentIcon(String? authority) {
    switch (authority) {
      case 'Police':
        return Icon(Icons.local_police, color: Colors.blue.shade800);
      case 'Hospital':
        return Icon(Icons.local_hospital, color: Colors.red);
      case 'Fire Department':
        return Icon(Icons.fire_truck, color: Colors.orange);
      default:
        return Icon(Icons.report, color: Colors.grey);
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown date';
    try {
      final dateTime = DateTime.parse(dateString);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Unknown date';
    }
  }

  Widget _buildQuickAccessButton(BuildContext context, String title, IconData icon, bool isEmergency) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ElevatedButton.icon(
        onPressed: () {
          _showAuthoritySelectionDialog(context, isEmergency);
        },
        icon: Icon(icon, color: isEmergency ? Colors.red : Colors.blue),
        label: Text(
          title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 5,
          shadowColor: Colors.black.withOpacity(0.2),
        ),
      ),
    );
  }

  void _navigateToIncidentFormPage(BuildContext context, bool isEmergency, String authority) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final position = await Geolocator.getCurrentPosition();
      final address = await getAddressFromLatLng(position.latitude, position.longitude);

      Navigator.pop(context);

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => IncidentFormPage(
            isEmergency: isEmergency,
            authority: authority,
            initialLocation: address,
            currentPosition: position, // Pass the Position object directly
          ),
        ),
      );
    } catch (e) {
      print("Error fetching location or address: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to fetch location. Please try again.")),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showAuthoritySelectionDialog(BuildContext context, bool isEmergency) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Select Authority"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.local_police, color: Colors.blue),
                title: Text("Police"),
                onTap: () {
                  if (!_isLoading) {
                    _navigateToIncidentFormPage(context, isEmergency, "Police");
                  }
                },
              ),
              Divider(),
              ListTile(
                leading: Icon(Icons.local_hospital, color: Colors.red),
                title: Text("Hospital"),
                onTap: () {
                  if (!_isLoading) {
                    _navigateToIncidentFormPage(context, isEmergency, "Hospital");
                  }
                },
              ),
              Divider(),
              ListTile(
                leading: Icon(Icons.fire_truck, color: Colors.orange),
                title: Text("Fire Department"),
                onTap: () {
                  if (!_isLoading) {
                    _navigateToIncidentFormPage(context, isEmergency, "Fire Department");
                  }
                },
              ),
              if (_isLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: CircularProgressIndicator(),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHelpResourceButton(BuildContext context, String title, IconData icon, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: Colors.blue.shade800),
        label: Text(
          title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 5,
          shadowColor: Colors.black.withOpacity(0.2),
        ),
      ),
    );
  }
}