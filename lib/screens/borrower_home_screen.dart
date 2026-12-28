import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/borrower_api.dart';
import '../data/business.dart';
import '../data/session.dart';
import '../theme.dart';
import '../widgets/borrower_ui.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'borrower_loan_screen.dart';
import 'change_password_screen.dart';
import 'login_screen.dart';
import 'pay_screen.dart';

const _red = Color(0xFFDC2626);

class BorrowerHomeScreen extends StatefulWidget {
  const BorrowerHomeScreen({super.key});

  @override
  State<BorrowerHomeScreen> createState() => _BorrowerHomeScreenState();
}

class _BorrowerHomeScreenState extends State<BorrowerHomeScreen> {
  MyData? data;
  bool loading = true;
  bool failed = false;
  int index = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final d = await fetchMyData();
      if (!mounted) return;
      setState(() {
        data = d;
        failed = false;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      final hadData = data != null;
      setState(() {
        failed = !hadData;
        loading = false;
      });
      if (hadData) {
        showMessage(context, 'Cannot refresh. Please check your internet.');
      }
    }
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
    if (loading && data == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (failed || data == null) {
      return Scaffold(
        body: Center(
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
                  onPressed: () {
                    setState(() => loading = true);
                    load();
                  },
                  child: const Text('Try again'),
                ),
                TextButton(onPressed: logout, child: const Text('Log Out')),
              ],
            ),
          ),
        ),
      );
    }

    final d = data!;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => index = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            _HomeTab(
                data: d,
                onRefresh: load,
                onGoTo: (i) => setState(() => index = i)),
            _PaymentsTab(data: d, onRefresh: load),
            _ProfileTab(data: d, onLogout: logout),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Payments'),
            NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile'),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- HOME

class _HomeTab extends StatelessWidget {
  const _HomeTab(
      {required this.data, required this.onRefresh, required this.onGoTo});
  final MyData data;
  final Future<void> Function() onRefresh;
  final void Function(int tab) onGoTo;

  Future<void> openLoan(BuildContext context, MyLoan l) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => BorrowerLoanScreen(loan: l, lender: data.lender)),
    );
    if (changed == true) onRefresh();
  }

  Future<void> pay(BuildContext context, MyLoan l) async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => PayScreen(loan: l, lender: data.lender)),
    );
    if (sent == true) onRefresh();
  }

  Widget balanceCard(BuildContext context) {
    final n = data.activeLoans.length;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF14532D), brandGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Total balance',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(money(data.totalBalance),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 4),
          Text(n == 0 ? 'No active loans' : '$n active loan(s)',
              style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget nextCard(BuildContext context, MyLoan l) {
    final scheduled = l.nextDate != null;
    final behind = scheduled ? l.behindSchedule : l.status == 'Overdue';
    final color = behind ? _red : Theme.of(context).colorScheme.primary;
    final date = l.nextDate ?? l.dueDate;
    final amount = scheduled ? l.nextAmount : l.balance;
    final title =
        behind ? 'Payment was due' : (scheduled ? 'Next payment' : 'Due date');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.event, color: color),
                const SizedBox(width: 8),
                Text(title,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(money(amount),
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.bold)),
                      Text('${formatDate(date)} • ${l.type}'),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => pay(context, l),
                  child: const Text('Pay now'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget loanCard(BuildContext context, MyLoan l) {
    final text = Theme.of(context).textTheme;
    final color = statusColor(context, l.status);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openLoan(context, l),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: typeColor(l.type).withValues(alpha: 0.15),
                    child: Icon(typeIcon(l.type),
                        color: typeColor(l.type), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            l.type == 'Item'
                                ? 'Item: ${l.itemName ?? ''}'
                                : '${l.type} loan',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        Text('Due ${formatDate(l.dueDate)}',
                            style: text.bodySmall),
                      ],
                    ),
                  ),
                  StatusChip(l.status, color),
                ],
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: l.progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Paid ${money(l.paid)}', style: text.bodySmall),
                  Text('Balance ${money(l.balance)}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final next = data.nextLoan;
    final waiting = data.loans.fold<int>(0, (s, l) => s + l.pending.length);
    final waitingAmount =
        data.loans.fold<int>(0, (s, l) => s + l.pendingAmount);
    final recent = data.allPayments.take(3).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Home'), actions: const [ThemeButton()]),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const BrandHeader(),
            Text('Hello, ${data.name}',
                style: text.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            balanceCard(context),
            const SizedBox(height: 8),
            if (next != null) nextCard(context, next),
            if (waiting > 0)
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.hourglass_top),
                  title: Text('$waiting payment(s) waiting'),
                  subtitle: Text(
                      '${money(waitingAmount)} • your lender will confirm it'),
                  onTap: () => onGoTo(1),
                ),
              ),
            const QlSection('My loans'),
            if (data.loans.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('You have no loans yet.'),
              ),
            for (final l in data.loans) loanCard(context, l),
            if (recent.isNotEmpty) ...[
              QlSection('Recent payments',
                  actionLabel: 'See all', onAction: () => onGoTo(1)),
              Card(
                child: Column(
                  children: [
                    for (final (l, p) in recent)
                      PaymentTile(payment: p, loanType: l.type),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- PAYMENTS

class _PaymentsTab extends StatelessWidget {
  const _PaymentsTab({required this.data, required this.onRefresh});
  final MyData data;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final rows = data.allPayments;
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: rows.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('No payments yet.')),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Column(
                      children: [
                        for (final (l, p) in rows)
                          PaymentTile(payment: p, loanType: l.type),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// -------------------------------------------------------------- PROFILE

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({required this.data, required this.onLogout});
  final MyData data;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final lender = data.lender;
    final business = (lender?['business_name'] as String?) ?? '';
    final gcashNumber = (lender?['gcash_number'] as String?) ?? '';
    final gcashName = (lender?['gcash_name'] as String?) ?? '';

    return Scaffold(
      appBar:
          AppBar(title: const Text('Profile'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(data.name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Borrower'),
            ),
          ),
          if (business.isNotEmpty || gcashNumber.isNotEmpty) ...[
            const QlSection('Your lender'),
            Card(
              child: Column(
                children: [
                  if (business.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.storefront),
                      title: Text(business),
                      subtitle: const Text('Business name'),
                    ),
                  if (gcashNumber.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.phone_android),
                      title: Text(gcashNumber),
                      subtitle: Text(
                          gcashName.isEmpty ? 'GCash' : 'GCash • $gcashName'),
                      trailing: IconButton(
                        icon: const Icon(Icons.copy),
                        onPressed: () async {
                          await Clipboard.setData(
                              ClipboardData(text: gcashNumber));
                          if (context.mounted) {
                            showMessage(context, 'Number copied');
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
          const QlSection('Account'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Change password'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: _red),
              title: const Text('Log Out'),
              onTap: onLogout,
            ),
          ),
        ],
      ),
    );
  }
}