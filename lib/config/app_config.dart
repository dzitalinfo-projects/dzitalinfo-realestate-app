class AppConfig {
  // Real backend base URL
  static const String baseUrl = 'https://kirbilifesciences.com/urban-estates-api';

  // Auth & User endpoints (from urban-estates-api)
  static const String loginUrl = '$baseUrl/login.php';
  static const String adminLoginUrl = '$baseUrl/admin_login.php';
  static const String registerUrl = '$baseUrl/register_customers.php';
  static const String masterDataUrl = '$baseUrl/users.php';

  // SMS OTP endpoints (add send_otp.php / verify_otp.php on your server if not inside login.php)
  static const String sendOtpUrl = '$baseUrl/login.php';
  static const String verifyOtpUrl = '$baseUrl/login.php';

  // Real Estate data endpoints
  static const String searchPropertiesUrl = '$baseUrl/get_properties.php';
  static const String myPropertiesUrl = '$baseUrl/get_user_properties.php';
  static const String addPropertyUrl = '$baseUrl/upload_property.php';
  static const String propertiesUrl = '$baseUrl/properties.php';
  static const String myLeadsUrl = '$baseUrl/get_users_enquiry.php';
  static const String enquiryUrl = '$baseUrl/enquiry.php';
  static const String myEarningsUrl = '$baseUrl/customer_commissions.php';
  static const String paymentsUrl = '$baseUrl/payments.php';
  static const String visitsUrl = '$baseUrl/visits.php';
  static const String locationsUrl = '$baseUrl/locations.php';
  static const String categoriesUrl = '$baseUrl/categories.php';

  // OTP settings
  static const String smsProvider = 'backend';
  static const int otpLength = 6;
  static const int otpTimeoutSeconds = 60;
}
