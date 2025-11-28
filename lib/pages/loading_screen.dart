import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'home_page.dart';
import 'authority_home_page.dart';

class LoadingScreen extends StatefulWidget {
  @override
  _LoadingScreenState createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  final supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _checkUserRoleAndRedirect();
  }

  Future<void> _checkUserRoleAndRedirect() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        // If no user, go back to login
        Navigator.pop(context);
        return;
      }

      // Fetch user role
      final response = await supabase
          .from('userData')
          .select('role')
          .eq('id', user.id)
          .single();

      final role = response['role'];

      // Redirect based on role
      if (role == "Police" || role == "Hospital") {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => AuthorityHomePage()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => HomePage()),
        );
      }
    } catch (e) {
      print("Error checking user role: $e");
      // Fallback to home page if there's an error
      // Navigator.pushReplacement(
      //   context,
      //   MaterialPageRoute(builder: (context) => HomePage()),
      // );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text("Logging in...", style: TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }
}