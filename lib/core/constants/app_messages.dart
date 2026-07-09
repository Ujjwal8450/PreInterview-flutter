class AppMessages {
  // =========================
  // NETWORK & API ERRORS
  // =========================
  static const String networkError = 'Please check your internet connection and try again.';
  static const String serverError = 'Something went wrong on our end. Please try again later.';
  static const String timeoutError = 'The connection timed out. Please try again.';
  static const String unauthorized = 'Your session has expired. Please log in again.';

  // =========================
  // AUTHENTICATION
  // =========================
  static const String loginSuccess = 'Welcome back!';
  static const String invalidCredentials = 'The email or password you entered is incorrect.';
  static const String missingFields = 'Please fill in both your email and password.';

  // =========================
  // GENERAL UI
  // =========================
  static const String loading = 'Loading...';
  static const String retry = 'Retry';
  static const String cancel = 'Cancel';
}