class AppConfig {
  // Real Estate PHP backend base URL
  static const String baseUrl = "https://kirbilifesciences.com/urban-estates-api";

  // Navy SMS OTP API
  static const String navyApiBase = "https://dzitalinfo.com/dzital_restaurant/navy_api";
  static const String navyApiKey = "dzital_key";
  static const String navyApiPswd = "Hibujji@123";

  // Working URL: triggers SMS with both dynamic mobile and app-generated OTP
  static String buildNavyCheckOtpUrl(String mobile, String otp) {
    final uri = Uri.parse(navyApiBase).replace(queryParameters: {
      "key": navyApiKey,
      "pswd": navyApiPswd,
      "transac": "check_otp",
      "mobile": mobile,
      "otp": otp,
    });
    return uri.toString();
  }

  // Real Estate data endpoints
  static const String loginUrl = "$baseUrl/login.php";
  static const String adminLoginUrl = "$baseUrl/admin_login.php";
  static const String registerUrl = "$baseUrl/register_customers.php";
  static const String masterDataUrl = "$baseUrl/users.php";
  static const String searchPropertiesUrl = "$baseUrl/get_properties.php";
  static const String myPropertiesUrl = "$baseUrl/get_user_properties.php";
  static const String addPropertyUrl = "$baseUrl/upload_property.php";
  static const String propertiesUrl = "$baseUrl/properties.php";
  static const String myLeadsUrl = "$baseUrl/get_users_enquiry.php";
  static const String enquiryUrl = "$baseUrl/enquiry.php";
  static const String myEarningsUrl = "$baseUrl/customer_commissions.php";
  static const String paymentsUrl = "$baseUrl/payments.php";
  static const String visitsUrl = "$baseUrl/visits.php";
  static const String leadsUrl = "$baseUrl/leads.php";
  static const String locationsUrl = "$baseUrl/locations.php";
  static const String categoriesUrl = "$baseUrl/categories.php";

  // Match 4-digit OTP format (e.g. 7894)
  static const int otpLength = 4;
  static const int otpTimeoutSeconds = 60;
}
