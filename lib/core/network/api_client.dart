import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/app_messages.dart';

class ApiClient {
  // 1. Centralized Headers
  // This automatically adds the JSON types and your Auth Token if provided.
  static Map<String, String> _getHeaders(String? token) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    
    return headers;
  }

  // 2. The POST Method (Used for Login, Submitting Data, etc.)
  static Future<dynamic> post(String url, {Map<String, dynamic>? body, String? token}) async {
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: _getHeaders(token),
        body: body != null ? jsonEncode(body) : null, // Auto-converts Dart Maps to JSON
      );

      return _processResponse(response);
    } catch (e) {
      // Temporarily throw the RAW error so it shows up in your Snackbar on the phone!
      throw 'RAW ERROR: $e'; 
    }
  }

  // 3. The GET Method (Used for fetching Dashboard stats, Questions, etc.)
  static Future<dynamic> get(String url, {String? token}) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: _getHeaders(token),
      );

      return _processResponse(response);
    } catch (e) {
      throw AppMessages.networkError;
    }
  }

  // 4. The Global Error Handler
  // Instead of checking status codes on every screen, we do it once here.
  static dynamic _processResponse(http.Response response) {
    // 200-299 means Success
    if (response.statusCode >= 200 && response.statusCode < 300) {
      // Auto-converts the JSON string back into a Dart Map/List
      return jsonDecode(response.body); 
    } 
    // 401 means the token expired or login failed
    else if (response.statusCode == 401) {
      throw AppMessages.unauthorized;
    } 
    // Anything else is a server failure
    else {
      // You can also try to parse the backend's specific error message here if needed
      throw AppMessages.serverError;
    }
  }
}