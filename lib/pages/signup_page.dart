import 'package:flutter/material.dart';
import 'home_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SignupPage extends StatefulWidget {
  @override
  _SignupPageState createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  bool isEmailSignup = true;
  bool isLoading = false;

  Future<void> signUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);
    try {
      final supabase = Supabase.instance.client;
      final response = await supabase.auth.signUp(
        email: isEmailSignup ? emailController.text.trim() : null,
        phone: !isEmailSignup ? phoneController.text.trim() : null,
        password: passwordController.text.trim(),
      );

      if (response.user != null) {
        await supabase.from('profiles').insert({
          'id': response.user!.id,
          
          'name': nameController.text.trim(),
          'email': isEmailSignup ? emailController.text.trim() : null,
          'phone': !isEmailSignup ? phoneController.text.trim() : null,
          'role': 'user',
          'approved': true,
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Signup successful!')),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => HomePage()),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Signup failed: ${e.toString()}")),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Sign Up")),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person_add, size: 80, color: Colors.red),
                  SizedBox(height: 20),
                  Text(
                    "User Sign Up",
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 20),
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(labelText: "Name"),
                    validator: (value) => value!.isEmpty ? "Enter your name" : null,
                  ),
                  SizedBox(height: 16),
                  if (isEmailSignup)
                    TextFormField(
                      controller: emailController,
                      decoration: InputDecoration(labelText: "Email"),
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) => 
                          value!.isEmpty ? "Enter your email" : 
                          !value.contains('@') ? "Invalid email format" : null,
                    )
                  else
                    TextFormField(
                      controller: phoneController,
                      decoration: InputDecoration(labelText: "Phone Number (include country code)"),
                      keyboardType: TextInputType.phone,
                      validator: (value) => 
                          value!.isEmpty ? "Enter your phone number" : 
                          value.length < 8 ? "Invalid phone number" : null,
                    ),
                  SizedBox(height: 16),
                  TextFormField(
                    controller: passwordController,
                    decoration: InputDecoration(labelText: "Password"),
                    obscureText: true,
                    validator: (value) => 
                        value!.isEmpty ? "Enter your password" : 
                        value.length < 6 ? "Password must be at least 6 characters" : null,
                  ),
                  SizedBox(height: 20),
                  if (isLoading)
                    CircularProgressIndicator()
                  else
                    ElevatedButton(
                      onPressed: signUp,
                      child: Text("Sign Up"),
                      style: ElevatedButton.styleFrom(
                        minimumSize: Size(double.infinity, 50),
                      ),
                    ),
                  SizedBox(height: 10),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        isEmailSignup = !isEmailSignup;
                        // Clear controllers when switching
                        if (isEmailSignup) {
                          phoneController.clear();
                        } else {
                          emailController.clear();
                        }
                      });
                    },
                    child: Text(isEmailSignup 
                        ? "Use Phone Number Instead" 
                        : "Use Email Instead"),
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