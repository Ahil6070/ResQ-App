import 'package:flutter/material.dart';
import 'package:test_run/pages/admin_page.dart';
import 'signup_page.dart';
import 'home_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginPage extends StatefulWidget {
  final bool fromProfileLogout;
  
  // Added parameter to track if coming from profile logout
  LoginPage({this.fromProfileLogout = false});
  
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  bool isEmailLogin = true;

  Future<void> login() async {
    if (_formKey.currentState!.validate()) {
      try {
        if (emailController.text.trim() == "admin@gmail.com" && passwordController.text.trim() == 'abc123') {


          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => AdminPage()),
          );
          return; 
        }
        

        final supabase = Supabase.instance.client;
        if (isEmailLogin) {
          // Email login
          await supabase.auth.signInWithPassword(
            email: emailController.text.trim(),
            password: passwordController.text.trim(),
          );
          
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => HomePage()),
          );
        } else {
          // Phone login
          await supabase.auth.signInWithPassword(
            phone: phoneController.text.trim(),
            password: passwordController.text.trim(),
          );
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => HomePage()),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Login failed: $e")),
        );
      }
    }
  }
  
  void forgotPassword() {
    if (isEmailLogin) {
      _forgotEmailPassword();
    } else {
      _forgotPhonePassword();
    }
  }
  
  void _forgotEmailPassword() {
    if (emailController.text.trim().isNotEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text("Reset Password"),
          content: Text("A password reset link will be sent to ${emailController.text.trim()}"),
          actions: [
            TextButton(
              onPressed: () async {
                try {
                  final supabase = Supabase.instance.client;
                  await supabase.auth.resetPasswordForEmail(emailController.text.trim());
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Password reset email sent")),
                  );
                } catch (e) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Failed to send reset email: $e")),
                  );
                }
              },
              child: Text("Send"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel"),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Please enter your email address")),
      );
    }
  }
  
  void _forgotPhonePassword() {
    if (phoneController.text.trim().isNotEmpty) {
      final TextEditingController otpController = TextEditingController();
      
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text("Reset Password"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("A verification code will be sent to ${phoneController.text.trim()}"),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  try {
                    final supabase = Supabase.instance.client;
                    // Request OTP for phone number
                    await supabase.auth.signInWithOtp(
                      phone: phoneController.text.trim(),
                    );
                    
                    // Show OTP input field
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text("Enter Verification Code"),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: otpController,
                              decoration: InputDecoration(labelText: "Verification Code"),
                              keyboardType: TextInputType.number,
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () async {
                              try {
                                // Verify OTP and set new password
                                await supabase.auth.verifyOTP(
                                  phone: phoneController.text.trim(),
                                  token: otpController.text.trim(),
                                  type: OtpType.recovery,
                                );
                                
                                // After verification, show password reset form
                                final TextEditingController newPasswordController = TextEditingController();
                                Navigator.pop(context);
                                
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text("Set New Password"),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextField(
                                          controller: newPasswordController,
                                          decoration: InputDecoration(labelText: "New Password"),
                                          obscureText: true,
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () async {
                                          try {
                                            // Update password
                                            await supabase.auth.updateUser(
                                              UserAttributes(
                                                password: newPasswordController.text,
                                              ),
                                            );
                                            Navigator.pop(context);
                                            Navigator.pop(context);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text("Password updated successfully")),
                                            );
                                          } catch (e) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text("Failed to update password: $e")),
                                            );
                                          }
                                        },
                                        child: Text("Update Password"),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: Text("Cancel"),
                                      ),
                                    ],
                                  ),
                                );
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text("Invalid verification code")),
                                );
                              }
                            },
                            child: Text("Verify"),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text("Cancel"),
                          ),
                        ],
                      ),
                    );
                  } catch (e) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Failed to send verification code: $e")),
                    );
                  }
                },
                child: Text("Send Verification Code"),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel"),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Please enter your phone number")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Remove back button when coming from profile logout
      appBar: widget.fromProfileLogout 
          ? AppBar(
              title: Text("Login"),
              automaticallyImplyLeading: false,
            )
          : AppBar(title: Text("Login")),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock, size: 80, color: Colors.red),
                  SizedBox(height: 20),
                  Text(
                    "Login",
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 20),
                  
                  if (isEmailLogin) ...[
                    TextFormField(
                      controller: emailController,
                      decoration: InputDecoration(labelText: "Email"),
                      validator: (value) => value!.isEmpty ? "Enter your email" : null,
                    ),
                    SizedBox(height: 16),
                  ] else ...[
                    TextFormField(
                      controller: phoneController,
                      decoration: InputDecoration(labelText: "Phone Number"),
                      validator: (value) => value!.isEmpty ? "Enter your phone number" : null,
                    ),
                    SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: passwordController,
                    decoration: InputDecoration(labelText: "Password"),
                    obscureText: true,
                    validator: (value) => value!.isEmpty ? "Enter your password" : null,
                  ),
                  SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: login,
                    child: Text("Login"),
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            isEmailLogin = !isEmailLogin;
                          });
                        },
                        child: Text(isEmailLogin 
                            ? "Login with Phone Number" 
                            : "Login with Email"),
                      ),
                      TextButton(
                        onPressed: forgotPassword,
                        child: Text("Forgot Password?"),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(context, 
                          MaterialPageRoute(builder: (context) => SignupPage()));
                    },
                    child: Text("Don't have an account? Sign Up"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}