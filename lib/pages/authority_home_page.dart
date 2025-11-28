import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_run/pages/user_profile_page.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:test_run/pages/incident_detail_page.dart';
import 'package:flutter/services.dart';

class AuthorityHomePage extends StatefulWidget {
  @override
  _AuthorityHomePageState createState() => _AuthorityHomePageState();
}

class _AuthorityHomePageState extends State<AuthorityHomePage> with SingleTickerProviderStateMixin {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> incidents = [];
  bool isLoading = true;
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    fetchIncidents();
    fetchRole();
    
    // Listen for tab changes
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    
    // Listen for search queries
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    fetchIncidents();
  }

  Future<void> fetchIncidents() async {
    setState(() {
      isLoading = true;
    });
    
    try {
      final response = await supabase.from('IncidentReport').select('*');
      setState(() {
        incidents = List<Map<String, dynamic>>.from(response);
        isLoading = false;
      });
    } catch (e) {
      print("Error fetching incidents: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> fetchRole() async {
    try {
      final response = await supabase.from('authorities').select('*');
      print(response);
    } catch (e) {
      print("Error fetching role: $e");
    }
  }

  Future<void> updateIncidentStatus(int incidentId, int index, bool newStatus) async {
    try {
      setState(() {
        incidents[index]['STATUS'] = newStatus;
      });

      await supabase
          .from('IncidentReport')
          .update({'STATUS': newStatus})
          .eq('id', incidentId);

      await fetchIncidents();
    } catch (e) {
      print("Error updating status: $e");
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'resolved':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> _shareIncidentDetails(Map<String, dynamic> incident) async {
    try {
      final description = incident['description'] ?? "No description";
      final location = incident['Location'] ?? "No location";
      final status = incident['STATUS'] == true ? "Resolved" : "Pending";
      
      await Share.share(
        'Incident Report\n\n'
        'Description: $description\n'
        'Location: $location\n'
        'Status: $status\n\n'
        'Reported on: ${incident['created_at'] ?? "Unknown date"}',
      );
    } catch (e) {
      print("Error sharing incident: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error sharing incident"))
      );
    }
  }

  List<Map<String, dynamic>> _filterIncidents(List<Map<String, dynamic>> incidents) {
    if (_searchQuery.isEmpty) {
      return incidents;
    }
    
    return incidents.where((incident) {
      final description = (incident['description'] ?? '').toLowerCase();
      final location = (incident['Location'] ?? '').toLowerCase();
      
      return description.contains(_searchQuery) || 
             location.contains(_searchQuery);
    }).toList();
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 80,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: fetchIncidents,
            icon: Icon(Icons.refresh),
            label: Text("Refresh"),
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text(
            "Loading incidents...",
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentCard(Map<String, dynamic> incident, int index) {
    final status = incident['STATUS'] == true;
    final createdAt = incident['created_at'] != null 
        ? DateTime.parse(incident['created_at']) 
        : null;
    final bool hasImage = incident['image_url'] != null;

    return Card(
      elevation: 2,
      margin: EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: status ? Colors.green.withOpacity(0.3) : Colors.orange.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => IncidentDetailPage(
                incident: incident,
                onStatusChanged: (incidentId, newStatus) {
                  setState(() {
                    final incidentIndex = incidents.indexWhere((i) => i['id'] == incidentId);
                    if (incidentIndex != -1) {
                      incidents[incidentIndex]['STATUS'] = newStatus;
                    }
                  });
                },
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with status and date
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: status ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status ? "resolved" : "pending"),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              status ? Icons.check_circle : Icons.pending,
                              size: 16,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              status ? "Resolved" : "Pending",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasImage) SizedBox(width: 8),
                      if (hasImage)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.photo,
                                size: 16,
                                color: Colors.white,
                              ),
                              SizedBox(width: 4),
                              Text(
                                "Photo",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (createdAt != null)
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 14,
                          color: Colors.grey[600],
                        ),
                        SizedBox(width: 4),
                        Text(
                          DateFormat('MMM dd, yyyy').format(createdAt),
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            
            // Content
            Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    incident['description'] ?? "No Description",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 16,
                        color: Colors.grey[600],
                      ),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          incident['Location'] ?? "No Location",
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[700],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  
                  // Image
                  if (hasImage)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        incident['image_url'],
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            height: 180,
                            width: double.infinity,
                            color: Colors.grey[200],
                            child: Center(
                              child: CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 180,
                          width: double.infinity,
                          color: Colors.grey[200],
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.broken_image, color: Colors.grey[400], size: 42),
                                SizedBox(height: 8),
                                Text(
                                  "Image not available",
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            
            // Actions
            Padding(
              padding: EdgeInsets.only(left: 8, right: 8, bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      _shareIncidentDetails(incident);
                    },
                    icon: Icon(Icons.share, size: 18),
                    label: Text("Share"),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => IncidentDetailPage(
                            incident: incident,
                            onStatusChanged: (incidentId, newStatus) {
                              setState(() {
                                final incidentIndex = incidents.indexWhere((i) => i['id'] == incidentId);
                                if (incidentIndex != -1) {
                                  incidents[incidentIndex]['STATUS'] = newStatus;
                                }
                              });
                            },
                          ),
                        ),
                      );
                    },
                    icon: Icon(Icons.remove_red_eye, size: 18),
                    label: Text("View"),
                  ),
                  if (!status)
                    TextButton.icon(
                      onPressed: () {
                        updateIncidentStatus(incident['id'], index, true);
                      },
                      icon: Icon(Icons.check_circle_outline, size: 18, color: Colors.green),
                      label: Text("Resolve", style: TextStyle(color: Colors.green)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingIncidents = _filterIncidents(
      incidents.where((incident) => incident['STATUS'] != true).toList()
    );
    final resolvedIncidents = _filterIncidents(
      incidents.where((incident) => incident['STATUS'] == true).toList()
    );

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search incidents...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                ),
                style: TextStyle(color: Colors.white),
                autofocus: true,
                cursorColor: Colors.white,
              )
            : Text("Authority Dashboard"),
        backgroundColor: Colors.indigo[700],
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_isSearching) {
                  _isSearching = false;
                  _searchController.clear();
                } else {
                  _isSearching = true;
                }
              });
            },
          ),
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: fetchIncidents,
          ),
          IconButton(
            icon: Icon(Icons.account_circle),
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
                  SnackBar(content: Text("User not logged in"))
                );
              }
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3.0,
          tabs: [
            Tab(
              icon: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.pending_actions),
                  SizedBox(width: 4),
                  Text("Pending (${pendingIncidents.length})"),
                ],
              ),
            ),
            Tab(
              icon: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline),
                  SizedBox(width: 4),
                  Text("Resolved (${resolvedIncidents.length})"),
                ],
              ),
            ),
          ],
        ),
      ),
      body: isLoading
          ? _buildLoadingIndicator()
          : incidents.isEmpty
              ? _buildEmptyState("No incidents found")
              : TabBarView(
                  controller: _tabController,
                  children: [
                    // Pending tab
                    pendingIncidents.isEmpty
                        ? _buildEmptyState("No pending incidents")
                        : RefreshIndicator(
                            onRefresh: fetchIncidents,
                            child: ListView.builder(
                              padding: EdgeInsets.all(16),
                              itemCount: pendingIncidents.length,
                              itemBuilder: (context, index) {
                                return _buildIncidentCard(
                                  pendingIncidents[index],
                                  incidents.indexWhere((i) => i['id'] == pendingIncidents[index]['id']),
                                );
                              },
                            ),
                          ),
                    
                    // Resolved tab
                    resolvedIncidents.isEmpty
                        ? _buildEmptyState("No resolved incidents")
                        : RefreshIndicator(
                            onRefresh: fetchIncidents,
                            child: ListView.builder(
                              padding: EdgeInsets.all(16),
                              itemCount: resolvedIncidents.length,
                              itemBuilder: (context, index) {
                                return _buildIncidentCard(
                                  resolvedIncidents[index],
                                  incidents.indexWhere((i) => i['id'] == resolvedIncidents[index]['id']),
                                );
                              },
                            ),
                          ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Create new incident functionality coming soon"),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
        child: Icon(Icons.add),
        backgroundColor: Colors.indigo[700],
      ),
    );
  }
}