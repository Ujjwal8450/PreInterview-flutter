import '../config/environment.dart';

class ApiEndpoints {
  static final String _baseUrl = Environment.baseUrl;

  static String get login => '$_baseUrl/rapi/auth/unified-login';
}
