class AppConfig {
  // Backend API base URL (from your old config/config.ts / config/api.ts)
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://YOUR_BACKEND_BASE_URL/api',
  );

  // Auth & OTP endpoints
  static const String sendOtpUrl = '$baseUrl/auth/send-otp';
  static const String verifyOtpUrl = '$baseUrl/auth/verify-otp';
  static const String loginUrl = '$baseUrl/auth/login';
  static const String registerUrl = '$baseUrl/auth/register';

  // Real Estate data endpoints
  static const String masterDataUrl = '$baseUrl/users';
  static const String searchPropertiesUrl = '$baseUrl/properties/search';
  static const String myPropertiesUrl = '$baseUrl/properties/my';
  static const String addPropertyUrl = '$baseUrl/properties';
  static const String myLeadsUrl = '$baseUrl/leads';
  static const String myEarningsUrl = '$baseUrl/earnings';

  // SMS OTP settings (for 2Factor / MSG91 / Twilio / custom backend)
  static const String smsProvider = 'backend'; // 'backend' | 'msg91' | '2factor'
  static const int otpLength = 6;
  static const int otpTimeoutSeconds = 60;
}
