import 'package:flutter/material.dart';
import '../data/database.dart';
import '../data/sync.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'loan_detail_screen.dart';
import 'new_loan_screen.dart';
import 'pending_payments_screen.dart';

class _Activity {
  const _Activity(this.date, this.name, this.what, this.amount, this.isIn);
  final DateTime date;
  final String name;
  final String what;
  final int amount;
  final bool isIn;
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.onGoTo});
  // 0 Home, 1 Loans, 2 Collect, 3 Customers, 4 More
  final void Function(int tab) onGoTo;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final sync = SyncService.instance;
  late final pending = sync.watchPending();
  late final loans = db.watchLoans();

  String get greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  void open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Widget syncCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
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
                        builder: (context, text, child) => Text(text),
                      ),
                      StreamBuilder<int>(
                        stream: pending,
                        builder: (context, snapshot) {
                          final n = snapshot.data ?? 0;
                          return Text(
                            n == 0
                                ? 'Nothing waiting'
                                : '$n change(s) waiting to upload',
                            style: Theme.of(context).textTheme.bodySmall,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: sync.busy,
                builder: (context, busy, child) => busy
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(64, 40)),
                        onPressed: () => sync.sync(),
                        child: const Text('Sync now'),
                      ),
              ),
            ],
          ),
        ),
      );

  Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Icon(icon,
                      size: 28, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LoanInfo>>(
      stream: loans,
      builder: (context, snapshot) {
        final list = snapshot.data ?? <LoanInfo>[];

        var released = 0, collected = 0, unpaid = 0, waiting = 0;
        var overdueBalance = 0, overdueCount = 0;
        final activity = <_Activity>[];
        final overdue = <LoanInfo>[];

        for (final i in list) {
          released += i.loan.principal;
          waiting += i.pendingCount;
          activity.add(_Activity(i.loan.dateReleased, i.borrower.name,
              'Loan released • ${i.loan.type}', i.loan.principal, false));
          for (final p in i.payments) {
            if (p.status == 'Confirmed' && p.method != 'Renewal') {
              collected += p.amount;
              activity.add(_Activity(p.paidAt, i.borrower.name,
                  'Payment • ${p.method}', p.amount, true));
            }
          }
          final s = i.status;
          if (s == 'Active' || s == 'Overdue') {
            final bal = i.balance > 0 ? i.balance : 0;
            unpaid += bal;
            if (s == 'Overdue') {
              overdueCount++;
              overdueBalance += bal;
              overdue.add(i);
            }
          }
        }
        activity.sort((a, b) => b.date.compareTo(a.date));
        overdue.sort((a, b) => a.loan.dueDate.compareTo(b.loan.dueDate));

        return Scaffold(
          appBar: AppBar(
            title: const Text('Home'),
            actions: [
              IconButton(
                tooltip: 'Pending payments',
                onPressed: () => open(const PendingPaymentsScreen()),
                icon: Badge(
                  isLabelVisible: waiting > 0,
                  label: Text('$waiting'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const BrandHeader(),
              Text('$greeting!',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const Text('Your lending business overview.'),
              const SizedBox(height: 8),
              syncCard(),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: QlMetric(
                      label: 'Total Released',
                      value: money(released),
                      icon: Icons.north_east,
                      color: const Color(0xFF0EA5E9),
                    ),
                  ),
                  Expanded(
                    child: QlMetric(
                      label: 'Total Collections',
                      value: money(collected),
                      icon: Icons.south_west,
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: QlMetric(
                      label: 'Still to collect',
                      value: money(unpaid),
                      icon: Icons.hourglass_bottom,
                      color: const Color(0xFFF59E0B),
                    ),
                  ),
                  Expanded(
                    child: QlMetric(
                      label: 'Overdue',
                      value: '$overdueCount loan(s)',
                      sub: money(overdueBalance),
                      icon: Icons.warning_amber_rounded,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ],
              ),
              const QlSection('Quick actions'),
              Row(
                spacing: 8,
                children: [
                  action(Icons.add_card, 'New Loan',
                      () => open(const NewLoanScreen())),
                  action(Icons.payments, 'Payment', () => widget.onGoTo(2)),
                  action(Icons.people, 'Customers', () => widget.onGoTo(3)),
                ],
              ),
              if (waiting > 0)
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.notifications_active),
                    title: Text('$waiting payment(s) waiting for you'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const PendingPaymentsScreen()),
                  ),
                ),
              if (overdue.isNotEmpty) ...[
                QlSection('Overdue', onAction: () => widget.onGoTo(2)),
                for (final i in overdue.take(3))
                  Card(
                    child: ListTile(
                      title: Text('${i.borrower.name} • ${i.loan.type}'),
                      subtitle: Text('Was due ${formatDate(i.loan.dueDate)}'),
                      trailing: Text(money(i.balance),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626))),
                      onTap: () =>
                          open(LoanDetailScreen(loanId: i.loan.id)),
                    ),
                  ),
              ],
              const QlSection('Recent activity'),
              if (activity.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No activity yet.'),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (final a in activity.take(6))
                        ListTile(
                          dense: true,
                          leading: Icon(
                            a.isIn ? Icons.south_west : Icons.north_east,
                            color: a.isIn
                                ? Theme.of(context).colorScheme.primary
                                : const Color(0xFF0EA5E9),
                          ),
                          title: Text(a.name),
                          subtitle: Text('${a.what} • ${formatDate(a.date)}'),
                          trailing: Text(
                            '${a.isIn ? '+' : '-'}${money(a.amount)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}