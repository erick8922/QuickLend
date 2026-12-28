import 'package:flutter/material.dart';
import '../data/logout.dart';
import '../widgets/brand.dart';
import '../widgets/ui.dart';
import 'analytics_screen.dart';
import 'change_password_screen.dart';
import 'lender_settings_screen.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key});

  void open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Widget item(BuildContext context, IconData icon, String title, String help,
          VoidCallback onTap) =>
      Card(
        child: ListTile(
          leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
          title: Text(title),
          subtitle: Text(help),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('More'),
        actions: const [ThemeButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const QlSection('Business'),
          item(context, Icons.insights, 'Analytics',
              'Charts, collections and loan performance',
              () => open(context, const AnalyticsScreen())),
          item(context, Icons.storefront, 'Business and GCash Details',
              'Your business name and how borrowers pay you',
              () => open(context, const LenderSettingsScreen())),
          const QlSection('Account'),
          item(context, Icons.lock_outline, 'Change Password',
              'Choose a new password for your account',
              () => open(context, const ChangePasswordScreen())),
          item(context, Icons.logout, 'Log Out',
              'Upload your changes and sign out',
              () => logoutLender(context)),
        ],
      ),
    );
  }
}