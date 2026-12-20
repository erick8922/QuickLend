import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/business.dart';
import 'data/session.dart';
import 'screens/borrower_home_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'theme.dart';
import 'widgets/brand.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://lqajdbegbwvtnazrllnv.supabase.co',
    publishableKey: 'sb_publishable_4gEpsX5BQUePBWifo6hX0Q_MCmrql3y',
  );
  await loadThemeMode();
  await loadBusinessName();

  Widget home = const LoginScreen();
  if (Supabase.instance.client.auth.currentSession != null) {
    final role = await loadRole();
    if (role == 'lender') home = const DashboardScreen();
    if (role == 'borrower') home = const BorrowerHomeScreen();
  }

  runApp(LendingApp(home: home));
}

class LendingApp extends StatelessWidget {
  const LendingApp({super.key, required this.home});
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, _) => MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        home: home,
      ),
    );
  }
}