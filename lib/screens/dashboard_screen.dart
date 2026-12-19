import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/database.dart';
import '../data/session.dart';
import '../data/sync.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'borrower_list_screen.dart';
import 'lender_settings_screen.dart';
import 'loan_list_screen.dart';
import 'login_screen.dart';
import 'new_loan_screen.dart';
import 'pending_payments_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final sync = SyncService.instance;
  late final pending = sync.watchPending();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    sync.sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync.sync();
  }

  Widget menu(IconData icon, String title, String help, Widget screen) => Card(
        child: ListTile(
          leading: Icon(icon,
              size: 36, color: Theme.of(context).colorScheme.primary),
          title: Text(title),
          subtitle: Text(help),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => screen)),
        ),
      );

  Widget stat(String title, String value) =>
      Card(child: ListTile(title: Text(title), trailing: Text(value)));

  Widget syncCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () {
                    if (sync.lastError == null) return;
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Sync details'),
                        content: Text(sync.lastError!),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ValueListenableBuilder<String>(
                        valueListenable: sync.message,
                        builder: (_, text, _) =>
                            Text(text, style: const TextStyle(fontSize: 16)),
                      ),
                      StreamBuilder<int>(
                        stream: pending,
                        builder: (_, snapshot) {
                          final n = snapshot.data ?? 0;
                          return Text(
                            n == 0
                                ? 'Nothing waiting'
                                : '$n change(s) waiting to upload',
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: sync.busy,
                builder: (_, busy, _) => busy
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : FilledButton(
                        onPressed: () => sync.sync(),
                        child: const Text('Sync now'),
                      ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          const ThemeButton(),
          TextButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Log Out'),
            onPressed: () async {
              final yes = await confirm(context, 'Log out?',
                  'You will need to log in again.', 'Log Out');
              if (!yes) return;
              await Supabase.instance.client.auth
                  .signOut(scope: SignOutScope.local);
              await clearRole();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (_) => false,
                );
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<List<LoanInfo>>(
        stream: db.watchLoans(),
        builder: (context, snapshot) {
          final list = snapshot.data ?? [];
          final collected = list
              .expand((i) => i.payments)
              .where((p) => p.method != 'Renewal' && p.status == 'Confirmed')
              .fold<int>(0, (sum, p) => sum + p.amount);
          final unpaid = list.fold<int>(0, (sum, i) => sum + i.balance);
          final overdue = list.where((i) => i.status == 'Overdue').length;
          final waiting = list.fold<int>(0, (sum, i) => sum + i.pendingCount);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const BrandHeader(),
              syncCard(),
              stat('Total collected', peso(collected)),
              stat('Still to collect', peso(unpaid)),
              stat('Overdue loans', '$overdue'),
              const SizedBox(height: 16),
              menu(
                  Icons.notifications_active,
                  'Pending Payments',
                  waiting == 0
                      ? 'No payments waiting'
                      : '$waiting payment(s) waiting for you',
                  const PendingPaymentsScreen()),
              menu(Icons.people, 'Borrowers', 'Add or edit your customers',
                  const BorrowerListScreen()),
              menu(Icons.add_card, 'New Loan', 'Lend money or an item',
                  const NewLoanScreen()),
              menu(Icons.receipt_long, 'Loans and Payments',
                  'Tap a loan to record a payment', const LoanListScreen()),
              menu(Icons.account_balance_wallet, 'My GCash Details',
                  'What your borrowers see when they pay',
                  const LenderSettingsScreen()),
            ],
          );
        },
      ),
    );
  }
}