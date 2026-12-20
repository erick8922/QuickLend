import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/borrower_api.dart';
import '../data/business.dart';
import '../data/database.dart' show peso;
import '../data/session.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'borrower_loan_screen.dart';
import 'change_password_screen.dart';
import 'login_screen.dart';

class BorrowerHomeScreen extends StatefulWidget {
  const BorrowerHomeScreen({super.key});

  @override
  State<BorrowerHomeScreen> createState() => _BorrowerHomeScreenState();
}

class _BorrowerHomeScreenState extends State<BorrowerHomeScreen> {
  late Future<MyData> future = fetchMyData();

  Future<void> refresh() async {
    setState(() => future = fetchMyData());
    try {
      await future;
    } catch (_) {}
  }

  Future<void> logout() async {
    final yes = await confirm(
        context, 'Log out?', 'You will need to log in again.', 'Log Out');
    if (!yes) return;
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    await clearRole();
    await clearBusinessName();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Loans'),
        actions: [
          const ThemeButton(),
          TextButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Log Out'),
            onPressed: logout,
          ),
        ],
      ),
      body: FutureBuilder<MyData>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandLogo(height: 90),
                    const SizedBox(height: 16),
                    const Text(
                      'Cannot load your loans. Please check your internet.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                        onPressed: refresh, child: const Text('Try again')),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data!;
          final owed = data.loans.fold<int>(0, (sum, l) => sum + l.balance);

          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const BrandHeader(),
                Text('Hello, ${data.name}', style: text.headlineSmall),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    title: const Text('Total balance'),
                    trailing: Text(peso(owed),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                  ),
                ),
                if (data.loans.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('You have no loans yet.'),
                  ),
                for (final l in data.loans)
                  Card(
                    child: ListTile(
                      title: Text(l.type == 'Item'
                          ? 'Item: ${l.itemName ?? ''}'
                          : '${l.type} loan'),
                      subtitle:
                          Text('${l.status} • Due ${formatDate(l.dueDate)}'),
                      trailing: Text(peso(l.balance)),
                      onTap: () async {
                        final changed = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BorrowerLoanScreen(
                                loan: l, lender: data.lender),
                          ),
                        );
                        if (changed == true) refresh();
                      },
                    ),
                  ),
                const SizedBox(height: 8),
                TextButton.icon(
                  icon: const Icon(Icons.lock),
                  label: const Text('Change password'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ChangePasswordScreen()),
                  ),
                ),
                const Text('Pull down to refresh.',
                    textAlign: TextAlign.center),
              ],
            ),
          );
        },
      ),
    );
  }
}