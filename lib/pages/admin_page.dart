import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


class AdminPage extends StatefulWidget {
  @override
  _AdminPageState createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> incidents = [];
  bool _isLoading = false;
  late RealtimeChannel _incidentsChannel;

  @override
  void initState() {
    super.initState();
    fetchIncidents();
    _setupRealtimeSubscription();
  }

  @override
  void dispose() {
    _incidentsChannel.unsubscribe();
    super.dispose();
  }

  void _setupRealtimeSubscription() {
    _incidentsChannel = supabase
        .channel('public:IncidentReport')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'IncidentReport',
          callback: (payload) {
            // Refresh incidents when any authority updates status
            fetchIncidents();
          },
        )
        .subscribe();
  }

  Future<void> fetchIncidents() async {
    if (_isLoading) return;
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      final List<dynamic> response = await supabase
          .from('IncidentReport')
          .select('*')
          .order('created_at', ascending: false);

      setState(() {
        incidents = response.cast<Map<String, dynamic>>(); // Casting to Map<String, dynamic>
      });
    } catch (e) {
      print("Error fetching incidents: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to load incidents: $e")),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingIncidents =
        incidents.where((incident) => incident['STATUS'] != true).toList();
    final resolvedIncidents =
        incidents.where((incident) => incident['STATUS'] == true).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Admin Dashboard",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.deepPurple,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh), 
            onPressed: fetchIncidents,
            tooltip: "Refresh incidents",
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : incidents.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inbox, size: 80, color: Colors.grey[400]),
                      SizedBox(height: 16),
                      Text(
                        "No incidents reported",
                        style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                      ),
                      SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: fetchIncidents,
                        icon: Icon(Icons.refresh),
                        label: Text("Refresh"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Dashboard Stats
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatCard(
                              title: "Total",
                              value: incidents.length.toString(),
                              icon: Icons.analytics,
                              color: Colors.blue,
                            ),
                            _buildStatCard(
                              title: "Pending",
                              value: pendingIncidents.length.toString(),
                              icon: Icons.pending_actions,
                              color: Colors.orange,
                            ),
                            _buildStatCard(
                              title: "Resolved",
                              value: resolvedIncidents.length.toString(),
                              icon: Icons.task_alt,
                              color: Colors.green,
                            ),
                          ],
                        ),
                      ),
                      
                      SizedBox(height: 24),
                      
                      // Pending Incidents Section
                      if (pendingIncidents.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, color: Colors.orange),
                            SizedBox(width: 8),
                            Text(
                              "Pending Incidents",
                              style: TextStyle(
                                fontSize: 22, 
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                        Divider(),
                        SizedBox(height: 8),
                        ...pendingIncidents
                            .map((incident) => _buildIncidentCard(incident))
                            .toList(),
                      ],
                      
                      SizedBox(height: 16),
                      
                      // Resolved Incidents Section
                      if (resolvedIncidents.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(Icons.check_circle_outline, color: Colors.green),
                            SizedBox(width: 8),
                            Text(
                              "Resolved Incidents",
                              style: TextStyle(
                                fontSize: 22, 
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                        Divider(),
                        SizedBox(height: 8),
                        ...resolvedIncidents
                            .map((incident) => _buildIncidentCard(incident))
                            .toList(),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 32),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildIncidentCard(Map<String, dynamic> incident) {
    final bool status = incident['STATUS'] == true;
    String incidentType = incident['isEmergency'] == true ? 'Emergency' : 'Non-Emergency';
    String authority = incident['authority'] ?? 'Not specified';
    DateTime? createdAt;
    
    if (incident['created_at'] != null) {
      try {
        createdAt = DateTime.parse(incident['created_at']);
      } catch (e) {
        print("Error parsing date: $e");
      }
    }

    return Card(
      elevation: 4,
      margin: EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    incident['description'] ?? "No Description",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  label: Text(
                    status ? "Resolved" : "Pending",
                    style: TextStyle(color: Colors.white),
                  ),
                  backgroundColor: status ? Colors.green : Colors.orange,
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              "Location: ${incident['Location'] ?? "No Location"}",
              style: TextStyle(fontSize: 16, color: Colors.grey[700]),
            ),
            SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  incident['isEmergency'] == true 
                      ? Icons.warning_amber 
                      : Icons.info_outline,
                  size: 16,
                  color: incident['isEmergency'] == true ? Colors.red : Colors.blue,
                ),
                SizedBox(width: 4),
                Text(
                  incidentType,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: incident['isEmergency'] == true ? Colors.red : Colors.blue,
                  ),
                ),
                SizedBox(width: 16),
                Icon(
                  _getAuthorityIcon(authority),
                  size: 16,
                  color: Colors.grey[700],
                ),
                SizedBox(width: 4),
                Text(
                  authority,
                  style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                ),
              ],
            ),
            if (createdAt != null) ...[ 
              SizedBox(height: 4),
              Text(
                "Reported on: ${_formatDate(createdAt)}",
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _getAuthorityIcon(String authority) {
    switch (authority) {
      case 'Police':
        return Icons.local_police;
      case 'Fire':
        return Icons.fireplace;
      case 'Hospital':
        return Icons.local_hospital;
      default:
        return Icons.info_outline;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month}-${date.day} ${date.hour}:${date.minute}';
  }
}
