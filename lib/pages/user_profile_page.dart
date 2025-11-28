import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // Import Supabase for logout
import 'login_page.dart'; // Import the LoginPage

class UserProfilePage extends StatefulWidget {
  final String? name; // User's name
  final String? email; // User's email
  final String? phone; // User's phone

  UserProfilePage({
    this.name,
    this.email,
    this.phone,
  });

  @override
  _UserProfilePageState createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  final supabase = Supabase.instance.client;
  String? role; // Store the role of the user

  @override
  void initState() {
    super.initState();
    fetchRole(); // Fetch the role when the page is initialized
  }

  Future<void> fetchRole() async {
    try {
      // Get the current logged-in user
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw Exception("User not logged in");
      }

      // Fetch the role from the 'userData' table using the user's ID
      final response = await supabase
          .from('userData')
          .select('role')
          .eq('uid', user.id)
          .single();

      setState(() {
        role = response['role'];
      });
    } catch (e) {
      print("Error fetching role: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Profile"),
        centerTitle: true,
        backgroundColor: Colors.blue.shade800, // Match your app's theme
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Profile Picture (Placeholder)
              CircleAvatar(
                radius: 60,
                backgroundColor: Colors.blue.shade800,
                child: Icon(
                  Icons.person,
                  size: 60,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 20),

              // User's Name
              Text(
                widget.name ?? 'No Name', // Display "No Name" if name is null
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade800,
                ),
              ),
              SizedBox(height: 10),

              // User's Role (if available)
              if (role != null) ...[
                ListTile(
                  leading: Icon(Icons.work, color: Colors.blue.shade800),
                  title: Text(
                    "Role",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  subtitle: Text(
                    role!,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                SizedBox(height: 10),
              ],

              // User's Email
              if (widget.email != null) ...[
                ListTile(
                  leading: Icon(Icons.email, color: Colors.blue.shade800),
                  title: Text(
                    "Email",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  subtitle: Text(
                    widget.email!,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                SizedBox(height: 10),
              ],

              // User's Phone
              if (widget.phone != null) ...[
                ListTile(
                  leading: Icon(Icons.phone, color: Colors.blue.shade800),
                  title: Text(
                    "Phone",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  subtitle: Text(
                    widget.phone!,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                SizedBox(height: 20),
              ],

              // Logout Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: ElevatedButton(
                  onPressed: () async {
                    // Log out the user
                    await supabase.auth.signOut();

                    // Navigate back to the login screen
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (context) => LoginPage(fromProfileLogout: true)),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red, // Red color for logout button
                    padding: EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 5,
                    shadowColor: Colors.black.withOpacity(0.2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout, color: Colors.white),
                      SizedBox(width: 10),
                      Text(
                        "Logout",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}