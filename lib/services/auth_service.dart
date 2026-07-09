import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/api_client.dart';
import '../core/constants/api_endpoints.dart';
import '../core/constants/app_messages.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userNameKey = 'user_name';
  static const String _userEmailKey = 'user_email';
  static const String _roleKey = 'user_role';
  static const String _userIdKey = 'user_id';
  static const String _studentIdKey = 'student_id';
  static const String _courseIdKey = 'course_id';
  static const String _instituteIdKey = 'institute_id';

  static Future<void> login(String username, String password) async {
    if (username.isEmpty || password.isEmpty) {
      throw AppMessages.missingFields;
    }

    // 1. Hit the live API
    final response = await ApiClient.post(
      ApiEndpoints.login,
      body: {
        'username': username,
        'password': password,
      },
    );

    // 2. Check the API's specific "status" flag
    if (response != null && response['status'] == true) {
      final prefs = await SharedPreferences.getInstance();
      
      // Save the token
      await prefs.setString(_tokenKey, response['token']);
      await prefs.setString(_roleKey, response['role']);
      
      // Extract and save the nested result data
      final result = response['result'];
      if (result != null) {
        await prefs.setString(_userEmailKey, result['email'] ?? '');
        await prefs.setString(_userNameKey, result['userName'] ?? '');
        await prefs.setString(_userIdKey, result['userid'] ?? '');
        await prefs.setString(_studentIdKey, result['studentid'] ?? '');
        await prefs.setString(_courseIdKey, result['courseid'] ?? '');
        await prefs.setString(_instituteIdKey, result['instituteid'] ?? '');
      }
    } else {
      // If status is false, throw the backend's message (e.g., "Invalid Password")
      throw response?['message'] ?? AppMessages.invalidCredentials;
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear(); // Clears all saved user data to ensure a clean logout
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    return token != null && token.isNotEmpty;
  }

  // Add this inside AuthService, right below isLoggedIn()
  static Future<Map<String, String>> getUserDetails() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'name': prefs.getString(_userNameKey) ?? 'Student',
      'email': prefs.getString(_userEmailKey) ?? '',
    };
  }
}