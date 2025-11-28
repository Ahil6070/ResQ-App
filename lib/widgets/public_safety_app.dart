import 'package:flutter/material.dart';
import 'package:test_run/pages/admin_page.dart';
import '../pages/home_page.dart';
import '../pages/login_page.dart';
import '../pages/signup_page.dart';

class PublicSafetyApp extends StatelessWidget {
  final Widget startingPage;
  final GlobalKey<NavigatorState> navigatorKey;

  const PublicSafetyApp({
    Key? key,
    required this.startingPage,
    required this.navigatorKey, required AdminPage home,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Public Safety App',
      navigatorKey: navigatorKey, // Use the navigator key here
      theme: ThemeData(
        colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.red).copyWith(
          secondary: Colors.orangeAccent,
        ),
        scaffoldBackgroundColor: Colors.grey[50],
        appBarTheme: AppBarTheme(
          elevation: 0,
          backgroundColor: Colors.transparent,
          iconTheme: IconThemeData(color: Colors.red),
          titleTextStyle: TextStyle(
            color: Colors.red,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: startingPage,
      debugShowCheckedModeBanner: false,
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/login':
            return MaterialPageRoute(builder: (context) => LoginPage());
          case '/signup':
            return MaterialPageRoute(builder: (context) => SignupPage());
          case '/home':
            return MaterialPageRoute(builder: (context) => HomePage());
          default:
            return null;
        }
      },
    );
  }
}