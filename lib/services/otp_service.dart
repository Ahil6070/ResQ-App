import 'package:http/http.dart' as http;
import 'dart:convert';

class OTPService {
  static Future<String> sendOTP(String phoneNumber) async {
    final uri = Uri.parse('http://10.0.2.2:8000/send-otp/$phoneNumber');

    final response = await http.get(uri);
    if (response.statusCode == 200) {
      final jsonData = json.decode(response.body);
      print("OTP SENT: ${jsonData['otp']}");
      return jsonData['otp'].toString(); 
    } else {
      throw Exception("Failed to send OTP");
    }
  }
}
