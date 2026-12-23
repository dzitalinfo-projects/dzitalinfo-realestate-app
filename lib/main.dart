import "package:flutter/material.dart";
import "pages/login_page.dart";
import "pages/register_page.dart";
import "pages/dashboard_page.dart";
import "pages/master_data_page.dart";
import "pages/search_properties_page.dart";
import "pages/my_properties_page.dart";
import "pages/my_leads_page.dart";
import "pages/my_earnings_page.dart";
import "pages/profile_page.dart";

void main() => runApp(const RealEstateApp());

class RealEstateApp extends StatelessWidget {
  const RealEstateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Dzitalinfo Real Estate",
      debugShowCheckedModeBanner: false,
      initialRoute: "/login",
      routes: {
        "/login": (_) => const LoginPage(),
        "/register": (_) => const RegisterPage(),
        "/dashboard": (_) => const DashboardPage(),
        "/master-data": (_) => const MasterDataPage(),
        "/search-properties": (_) => const SearchPropertiesPage(),
        "/my-properties": (_) => const MyPropertiesPage(),
        "/my-leads": (_) => const MyLeadsPage(),
        "/my-earnings": (_) => const MyEarningsPage(),
        "/profile": (_) => const ProfilePage(),
      },
    );
  }
}
